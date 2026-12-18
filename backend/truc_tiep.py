"""
Dem cay truc tiep tu camera dien thoai (realtime).

CACH HOAT DONG
    App mo camera, cu chup mot khung hinh nho la gui len may chu qua
    WebSocket. May chu chay tracking tren tung khung ngay khi nhan, tra ve
    vien cay va so thu tu de app ve de len man hinh camera.

CACH DEM - giong het khi dem tren video quay san
    BoT-SORT gan ID cho tung cay. Mot ID chi duoc tinh la cay that khi da
    xuat hien du MIN_FRAME_TRUC_TIEP khung hinh, de loai cac ID rac sinh ra
    do mat dau. Khac biet duy nhat: video quay san biet truoc toan bo khung
    hinh nen loc mot lan o cuoi, con o day khung den toi dau xet toi do -
    ID nao vua du so khung la duoc cong vao tong ngay luc do.

    Ket qua cuoi cung trung khop voi cach loc cua video: tong so cay bang so
    ID xuat hien tu MIN_FRAME_TRUC_TIEP khung tro len.

SO THU TU
    ID cua BoT-SORT nhay coc (3, 5, 8, 15...) vi ID rac cung chiem so. Cay
    da duoc dem se mang so thu tu 1, 2, 3... theo thu tu duoc dem, nen so
    lon nhat tren man hinh chinh la tong so cay.
"""
import io
import struct
import time
from collections import Counter, defaultdict

import cv2
import numpy as np
from PIL import Image, ImageOps

import config
import dem_cay
import mat_do as md
import ve_ket_qua as ve


def doc_jpeg(du_lieu: bytes):
    """
    Giai ma JPEG tu dien thoai thanh anh BGR cho OpenCV.

    Dung PIL thay vi cv2.imdecode vi anh chup tu dien thoai thuong luu
    huong xoay trong the EXIF chu khong xoay that diem anh. Khong xu ly
    EXIF thi cay se bi nam ngang so voi man hinh.
    """
    anh = Image.open(io.BytesIO(du_lieu))
    anh = ImageOps.exif_transpose(anh).convert("RGB")
    return cv2.cvtColor(np.asarray(anh), cv2.COLOR_RGB2BGR)


def doc_khung(du_lieu: bytes):
    """
    Giai ma mot khung hinh app gui len. Tra ve (anh BGR, jpeg de luu video).

    Co hai kieu:
      - JPEG (app cu, chup bang takePicture).
      - Khung xem truoc cua camera dang YUV420 (I420) da thu nho, app moi
        gui kieu nay vi khong phai chup anh that nen nhanh hon nhieu.
        12 byte dau: "YUV4", rong, cao, goc xoay (so nguyen 2 byte).
    """
    if du_lieu[:4] != b"YUV4":
        return doc_jpeg(du_lieu), du_lieu
    w, h, xoay = struct.unpack("<HHH", du_lieu[4:10])
    n = w * h * 3 // 2
    if w < 16 or h < 16 or len(du_lieu) < 12 + n:
        raise ValueError("Khung hình bị lỗi")
    i420 = np.frombuffer(du_lieu, np.uint8, n, 12).reshape(h * 3 // 2, w)
    anh = cv2.cvtColor(i420, cv2.COLOR_YUV2BGR_I420)
    # khung tu cam bien nam ngang, xoay theo goc cam bien cho dung chieu
    quay = {90: cv2.ROTATE_90_CLOCKWISE, 180: cv2.ROTATE_180,
            270: cv2.ROTATE_90_COUNTERCLOCKWISE}.get(xoay)
    if quay is not None:
        anh = cv2.rotate(anh, quay)
    jpeg = cv2.imencode(".jpg", anh, [cv2.IMWRITE_JPEG_QUALITY, 80])[1].tobytes()
    return anh, jpeg


def _rut_gon(poly):
    """Bot diem cua vien cay cho goi tin nhe hon, sai lech duoi 2 diem anh."""
    p = cv2.approxPolyDP(poly.reshape(-1, 1, 2).astype(np.float32), 2.0, True)
    return p.reshape(-1, 2).round().astype(int).tolist()


class PhienDem:
    """Mot lan dem truc tiep, tu luc bam Bat dau den luc bam Dung."""

    def __init__(self, min_frame=None, conf=None, ma_loai=None):
        # Moi phien mot doi tuong mo hinh rieng: bo theo doi gan vao doi
        # tuong mo hinh, dung chung thi ID cua phien truoc lan sang phien sau.
        self.model = dem_cay.nap_theo_loai(ma_loai)
        self.min_frame = min_frame or config.MIN_FRAME_TRUC_TIEP
        self.conf = conf or config.CONF_MIN

        self.dem_id = Counter()     # ID -> so khung hinh da xuat hien
        self.lop_id = defaultdict(Counter)  # ID -> so lan doan la tung loai
        self.so_thu_tu = {}         # ID da duoc dem -> so thu tu 1, 2, 3...
        self.cac_khung = []         # du lieu tung khung, de dung video cuoi
        self.co_khung = None        # (rong, cao) cua khung dau tien
        self.bat_dau = time.time()

    @property
    def tong(self):
        return len(self.so_thu_tu)

    @property
    def tong_khung(self):
        return len(self.cac_khung)

    def xu_ly(self, du_lieu: bytes) -> dict:
        """Xu ly mot khung hinh, tra ve thong tin de app ve len man hinh."""
        t0 = time.time()
        anh, du_lieu_jpeg = doc_khung(du_lieu)
        # Bo theo doi (bu chuyen dong camera) can moi khung cung kich thuoc,
        # khung lech co (vd xoay may giua chung) thi dua ve co khung dau.
        if self.co_khung is None:
            self.co_khung = anh.shape[1], anh.shape[0]
        elif (anh.shape[1], anh.shape[0]) != self.co_khung:
            anh = cv2.resize(anh, self.co_khung)
        h, w = anh.shape[:2]

        kq = self.model.track(anh, persist=True, conf=self.conf,
                              imgsz=dem_cay.co_anh(*anh.shape[:2]), tracker="botsort.yaml",
                              verbose=False)[0]

        items = []
        polys_tat_ca = ([p for p in kq.masks.xy if len(p) >= 3]
                        if kq.masks is not None else [])
        che_phu = md.do_che_phu(polys_tat_ca, w, h)
        if kq.boxes is not None and kq.boxes.id is not None:
            for i, tid in enumerate(kq.boxes.id.int().tolist()):
                box = list(map(int, kq.boxes.xyxy[i].tolist()))
                if not dem_cay.hop_le(box, w, h):
                    continue

                self.dem_id[tid] += 1
                self.lop_id[tid][self.model.names[int(kq.boxes.cls[i])]] += 1
                if (self.dem_id[tid] >= self.min_frame
                        and tid not in self.so_thu_tu):
                    self.so_thu_tu[tid] = self.tong + 1

                poly = None
                if kq.masks is not None and i < len(kq.masks.xy):
                    poly = kq.masks.xy[i]
                tam = dem_cay.xac_dinh_tam(poly) if poly is not None else None
                if tam is None:
                    tam = ((box[0] + box[2]) / 2, (box[1] + box[3]) / 2)

                items.append({"id": tid, "box": box, "poly": poly, "tam": tam})

        if len(self.cac_khung) < config.SO_KHUNG_LUU_TOI_DA:
            self.cac_khung.append({
                "jpeg": du_lieu_jpeg,
                "tong": self.tong,
                "che_phu": che_phu,
                "items": [{"id": it["id"], "box": it["box"],
                           "poly": (it["poly"].astype(np.int32)
                                    if it["poly"] is not None else None)}
                          for it in items],
            })
        else:
            # khong giu anh nua, chi giu ID de tinh mat do trung binh
            self.cac_khung.append({"jpeg": None, "tong": self.tong,
                                   "che_phu": che_phu,
                                   "items": [{"id": it["id"]} for it in items]})

        cay = []
        for it in items:
            stt = self.so_thu_tu.get(it["id"])
            cay.append({
                "so": stt,                   # None = chua du khung, chua dem
                "tam": [round(it["tam"][0]), round(it["tam"][1])],
                "vien": _rut_gon(it["poly"]) if it["poly"] is not None else [],
            })

        return {
            "w": w,
            "h": h,
            "tong": self.tong,
            "trong_khung": sum(1 for c in cay if c["so"] is not None),
            "khung_thu": len(self.cac_khung),
            "che_phu": che_phu,
            "cay": cay,
            "loai_cay": dem_cay.loai_theo_id(self.lop_id, self.so_thu_tu),
            "ms": round((time.time() - t0) * 1000),
        }

    def ket_thuc(self, duong_dan_ra=None):
        """
        Tong ket phien dem. Tra ve giong dem_cay.xu_ly_video:
            (so_cay, thong_tin, khung_tieu_bieu, dem_moi_khung)
        Neu co duong_dan_ra thi dung lai video co ve vien va so thu tu.
        """
        ids_that = set(self.so_thu_tu)
        dem_moi_khung = [sum(1 for it in k["items"] if it["id"] in ids_that)
                         for k in self.cac_khung]
        thoi_gian = max(time.time() - self.bat_dau, 0.001)
        che_phu = [k["che_phu"] for k in self.cac_khung]

        thong_tin = {
            "id_tho": len(self.dem_id),
            "id_sau_loc": len(ids_that),
            "tong_khung_hinh": len(self.cac_khung),
            "nguong_loc": self.min_frame,
            "trung_binh_moi_khung": (round(sum(dem_moi_khung) / len(dem_moi_khung), 1)
                                     if dem_moi_khung else 0),
            "che_phu_tb": (round(sum(che_phu) / len(che_phu), 1)
                           if che_phu else None),
            "thoi_gian_giay": round(thoi_gian, 1),
            "khung_moi_giay": round(len(self.cac_khung) / thoi_gian, 1),
            "nguong_tin_cay": self.conf,
            "loai_cay": dem_cay.loai_theo_id(self.lop_id, ids_that),
        }

        co_anh = [k for k in self.cac_khung if k["jpeg"] is not None]
        if duong_dan_ra is None or not co_anh:
            return len(ids_that), thong_tin, [], dem_moi_khung

        # --- dung lai video tu cac khung da nhan ---
        h, w = doc_jpeg(co_anh[0]["jpeg"]).shape[:2]
        fps = max(1.0, min(30.0, thong_tin["khung_moi_giay"]))
        out = cv2.VideoWriter(str(duong_dan_ra),
                              cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))

        n = len(co_anh)
        moc_tieu_bieu = ([int(n * t) for t in (0.15, 0.4, 0.65, 0.9)]
                         if n > 10 else [])
        khung_tieu_bieu = []

        for idx, k in enumerate(co_anh):
            frame = doc_jpeg(k["jpeg"])
            if frame.shape[:2] != (h, w):
                frame = cv2.resize(frame, (w, h))

            # Chi ve cay da duoc dem TINH DEN KHUNG NAY, ghi so thu tu thay
            # cho ID goc. Nho vay video xem lai khop voi nhung gi nguoi dung
            # thay tren man hinh luc dem: so tren cay khong vuot qua Tong.
            items = [{"id": self.so_thu_tu[it["id"]], "box": it["box"],
                      "poly": it["poly"]}
                     for it in k["items"]
                     if it["id"] in ids_that
                     and self.so_thu_tu[it["id"]] <= k["tong"]]

            frame = ve.ve_khung_video(frame, items, len(items), k["tong"],
                                      idx + 1, n)
            out.write(frame)

            if idx in moc_tieu_bieu:
                nho = cv2.resize(frame, (min(w, 900), int(h * min(w, 900) / w)))
                khung_tieu_bieu.append(nho)

        out.release()
        return len(ids_that), thong_tin, khung_tieu_bieu, dem_moi_khung
