"""
Thuat toan nhan dien, xac dinh tam, dem va tracking.
"""
import math
import queue
import threading
from collections import Counter, defaultdict

import cv2
import numpy as np
import torch
from ultralytics import YOLO

import config
import mat_do as md
import ve_ket_qua as ve


# Moi doi tuong mo hinh chi cho mot luong dung mot luc. Hai yeu cau cung
# goi predict/track tren mot mo hinh se lan trang thai cua nhau (dem sai,
# hoac OpenCV bao loi va may chu tra ve 500).
_khoa = {}


def khoa_mo_hinh(model):
    return _khoa.setdefault(id(model), threading.Lock())


# ---------------------------------------------------------------------------
# NAP MO HINH
# ---------------------------------------------------------------------------

def nap_mo_hinh(pt=None, ov=None):
    """
    Thu tu uu tien: card NVIDIA (nhanh nhat) -> ban OpenVINO tren CPU
    (nhanh hon ~3 lan) -> best.pt tren CPU.
    """
    pt = pt or config.DUONG_DAN_MODEL
    ov = ov or config.DUONG_DAN_MODEL_NHANH
    if torch.cuda.is_available():
        m = YOLO(str(pt))
        m.overrides["device"] = 0       # moi lan predict/track deu chay tren GPU
        m.predict(np.zeros((640, 448, 3), np.uint8), imgsz=(640, 448), verbose=False)
        return m
    xml = ov / "best.xml"
    if xml.exists() and xml.stat().st_mtime < pt.stat().st_mtime:
        # best.pt vua train lai ma chua xuat lai -> ban OpenVINO da cu
        print("best.pt mới hơn bản OpenVINO, tạm dùng best.pt. Xuất lại bằng lệnh: "
              "yolo export model=models/best.pt format=openvino dynamic=True")
    elif ov.exists():
        try:
            _chi_dung_cpu()
            m = YOLO(str(ov), task="segment")
            # chay thu anh ngang va anh doc: thieu thu vien openvino, hoac
            # ban xuat cu khong co dynamic=True thi loi ngay o day
            for h, w in ((384, 640), (640, 448)):
                m.predict(np.zeros((h, w, 3), np.uint8), imgsz=(h, w), verbose=False)
            return m
        except Exception as e:
            print("Không dùng được mô hình OpenVINO, chuyển sang best.pt. "
                  "Xuất lại bằng lệnh: yolo export model=models/best.pt "
                  f"format=openvino dynamic=True\n  Lỗi: {e!r}")
    return YOLO(str(pt))


def dung_ban_3lop(ma_loai):
    """Khu vuc sup lo (hoac khong co ban 2 lop) thi dung ban 3 lop."""
    return (ma_loai in config.LOAI_DUNG_BAN_3LOP
            or not config.DUONG_DAN_MODEL_2LOP.exists())


def nap_theo_loai(ma_loai):
    if dung_ban_3lop(ma_loai):
        return nap_mo_hinh()
    return nap_mo_hinh(config.DUONG_DAN_MODEL_2LOP, config.DUONG_DAN_MODEL_2LOP_NHANH)


def ten_mo_hinh(m):
    """De in ra luc khoi dong may chu."""
    if m.overrides.get("device") == 0:
        return f"best.pt trên GPU {torch.cuda.get_device_name(0)}"
    return "OpenVINO (CPU)" if isinstance(m.model, str) else "best.pt (CPU)"


def _chi_dung_cpu():
    """
    Ultralytics de OpenVINO tu chon thiet bi (AUTO), tren laptop co card
    Intel no thu chay bang card do hoa, bao loi kernel va ket qua co the
    lech. Ep chay tren CPU cho on dinh.
    """
    import openvino as ov
    if getattr(ov.Core, "_da_ep_cpu", False):
        return
    goc = ov.Core.compile_model

    def compile_cpu(self, model, device_name=None, config=None):
        return goc(self, model, "CPU", config or {})
    ov.Core.compile_model = compile_cpu
    ov.Core._da_ep_cpu = True


def co_anh(h, w, canh=640):
    """
    Kich thuoc dua vao mo hinh: canh dai 640, giu ty le, lam tron len boi
    cua 32. best.pt tu lam viec nay, ban OpenVINO thi phai dua vao, neu
    khong anh se bi don thanh 640 x 640 va so cay nhan ra lech di.
    """
    r = canh / max(h, w)
    return (math.ceil(round(h * r) / 32) * 32, math.ceil(round(w * r) / 32) * 32)


# ---------------------------------------------------------------------------
# NHAN DIEN LOAI CAY
# ---------------------------------------------------------------------------

def loai_nhieu_nhat(ds_lop):
    """
    Loai cay cua ca lan do = lop xuat hien nhieu nhat, vai cay bi doan nham
    cung khong sao. Mo hinh cu chi co mot lop 'cay' thi tra ve None.
    """
    dem = Counter(l for l in ds_lop if l != "cay")
    return dem.most_common(1)[0][0] if dem else None


def loai_theo_id(lop_id, ids):
    """
    Video va dem truc tiep: moi cay (ID) lay lop no duoc doan nhieu nhat qua
    cac khung, roi moi lay loai nhieu nhat tren cac cay da dem.
    """
    return loai_nhieu_nhat([lop_id[t].most_common(1)[0][0]
                            for t in ids if lop_id[t]])


# ---------------------------------------------------------------------------
# XAC DINH TAM
# ---------------------------------------------------------------------------

def xac_dinh_tam(polygon):
    """
    Trong tam hinh hoc cua da giac, tinh qua moment:
        Cx = M10/M00,  Cy = M01/M00

    Dung trong tam thay vi tam khung chu nhat vi la cay toa khong deu,
    tam khung chu nhat de roi vao khoang trong giua cac la.
    """
    M = cv2.moments(np.asarray(polygon, np.float32))
    if M["m00"] == 0:
        return None
    return (M["m10"] / M["m00"], M["m01"] / M["m00"])


# ---------------------------------------------------------------------------
# LOC VUNG THUA O BIEN
# ---------------------------------------------------------------------------

def hop_le(box, w_anh, h_anh):
    """
    Loai vung vua cham mep anh vua co dien tich nho.

    Quy tac gan nhan cua nhom la "chi tinh cay khi thay tam", nhung mo hinh
    khong hoc duoc khai niem nay nen van khoanh nhung chiec la tho vao tu mep.
    Vung cham mep nhung dien tich lon la cay that bi cat -> van giu.
    """
    x1, y1, x2, y2 = box
    le = config.LE_ANH
    cham_mep = (x1 < w_anh * le or y1 < h_anh * le or
                x2 > w_anh * (1 - le) or y2 > h_anh * (1 - le))
    ti_le = (x2 - x1) * (y2 - y1) / (w_anh * h_anh)
    return not (cham_mep and ti_le < config.DIEN_TICH_BIEN_MIN)


# ---------------------------------------------------------------------------
# DEM TREN ANH
# ---------------------------------------------------------------------------

def _xep_thu_tu_doc(items):
    """
    Danh so cay theo thu tu doc sach: tung hang tu tren xuong, trong hang tu
    trai sang phai. Nho vay doi chieu so cay voi anh de dang hon.
    Hai cay cung hang neu tam lech nhau chua toi nua chieu cao cay.
    """
    ds = sorted(items, key=lambda it: it["tam"][1])
    hang, ket_qua = [], []
    for it in ds:
        cao = it["box"][3] - it["box"][1]
        if hang and it["tam"][1] - hang[0]["tam"][1] > cao * 0.5:
            ket_qua += sorted(hang, key=lambda x: x["tam"][0])
            hang = []
        hang.append(it)
    ket_qua += sorted(hang, key=lambda x: x["tam"][0])
    for i, it in enumerate(ket_qua, 1):
        it["so"] = i
    return ket_qua


def dem_tren_anh(model, anh_bgr, conf=None):
    """
    Tra ve (items, polys_tat_ca):
        items         cay hop le, moi cay {"so", "tam", "poly", "box", "lop"}
        polys_tat_ca  moi vung mo hinh nhan ra (de tinh do che phu)
    """
    conf = conf or config.CONF_MIN
    h, w = anh_bgr.shape[:2]
    with khoa_mo_hinh(model):
        kq = model.predict(anh_bgr, conf=conf, imgsz=co_anh(h, w), verbose=False)[0]

    items, polys_tat_ca = [], []
    if kq.masks is not None:
        for i, poly in enumerate(kq.masks.xy):
            if len(poly) < 3:
                continue
            polys_tat_ca.append(poly)
            box = kq.boxes.xyxy[i].tolist()
            if not hop_le(box, w, h):
                continue
            tam = xac_dinh_tam(poly)
            if tam is None:
                continue
            items.append({"tam": tam, "poly": poly.astype(np.int32),
                          "box": [int(v) for v in box],
                          "lop": model.names[int(kq.boxes.cls[i])]})

    return _xep_thu_tu_doc(items), polys_tat_ca


# ---------------------------------------------------------------------------
# DEM TREN VIDEO + XUAT VIDEO CO MASK
# ---------------------------------------------------------------------------

def _dat(hang, x, dung):
    """Dua vao hang doi, bo cuoc neu luong chinh da dung."""
    while not dung.is_set():
        try:
            hang.put(x, timeout=0.5)
            return
        except queue.Full:
            pass


XOAY = {90: cv2.ROTATE_90_CLOCKWISE, 180: cv2.ROTATE_180,
        270: cv2.ROTATE_90_COUNTERCLOCKWISE}


def mo_video(duong_dan):
    """
    Mo video kem goc xoay. Dien thoai quay doc van luu khung ngang va ghi
    goc xoay vao thong tin file; OpenCV khong tu xoay nen phai tu xoay,
    neu khong video ket qua bi nam ngang.
    """
    cap = cv2.VideoCapture(str(duong_dan), cv2.CAP_FFMPEG,
                           [cv2.CAP_PROP_HW_ACCELERATION, config.GIAI_MA_VIDEO])
    if not cap.isOpened():          # may khong ho tro giai ma bang card
        cap = cv2.VideoCapture(str(duong_dan))
    cap.set(cv2.CAP_PROP_ORIENTATION_AUTO, 0)
    goc = int(cap.get(cv2.CAP_PROP_ORIENTATION_META) or 0) % 360
    return cap, XOAY.get(goc)


def _doc_video(cap, buoc, hang, dung, xoay=None):
    """
    Luong phu: giai ma video, chi lay 1 khung moi `buoc` khung (khung bo qua
    dung grab() cho nhanh), thu nho ve canh dai CANH_VIDEO_RA roi dua vao
    hang doi. Theo doi tren khung 720 thay vi 1080p cung nhanh hon.
    """
    idx = 0
    while not dung.is_set():
        if idx % buoc:
            ok, frame = cap.grab(), None
        else:
            ok, frame = cap.read()
        if not ok:
            break
        if frame is not None:
            r = config.CANH_VIDEO_RA / max(frame.shape[:2])
            if r < 1:
                frame = cv2.resize(frame, (round(frame.shape[1] * r), round(frame.shape[0] * r)),
                                   interpolation=cv2.INTER_AREA)
            if xoay is not None:            # xoay sau khi thu nho cho nhe
                frame = cv2.rotate(frame, xoay)
            _dat(hang, frame, dung)
        idx += 1
    _dat(hang, None, dung)


def xu_ly_video(model, *ts, **k):
    """Xem _xu_ly_video. Khoa mo hinh trong luc xu ly ca video."""
    with khoa_mo_hinh(model):
        return _xu_ly_video(model, *ts, **k)


def _xu_ly_video(model, duong_dan_video, duong_dan_ra=None,
                 conf=None, min_frame=None):
    """
    Dem cay tren video bang tracking, dong thoi xuat video co to mask.

    VAN DE 1 — mot cay bi dem nhieu lan
        Video la chuoi khung hinh. Mot cay xuat hien 3 giay se co mat trong
        90 khung hinh. Cong don thi dem sai gap hang chuc lan.
      -> Bo theo doi (BoT-SORT) gan ID co dinh cho tung cay.

    VAN DE 2 — ID nhieu do mat dau
        Khi cay bi che khuat hoac do tin cay dao dong quanh nguong, bo theo
        doi coi la vat the moi va cap ID moi.
        Thuc nghiem: 37 ID cho 31 cay that (sai 19,4%).
      -> Chi giu ID xuat hien tu min_frame khung hinh tro len.
         Sau loc: 32 cay (sai 3,2%).

    SO TREN VIDEO
        ID cua BoT-SORT nhay coc (3, 5, 8...) vi ID rac cung chiem so. Video
        ket qua ghi so thu tu 1, 2, 3... theo luc cay xuat hien, nen so lon
        nhat tren video bang tong so cay.

    TANG TOC
        Chi xu ly khoang 10 khung/giay, thu nho khung ve canh dai 720 (xoay dung chieu), dua
        vao mo hinh o 512, giai ma video o luong phu, dung ban OpenVINO neu co.

    Tra ve: (so_cay, thong_tin, khung_tieu_bieu, dem_moi_khung)
    """
    conf = conf or config.CONF_MIN
    min_frame = min_frame or config.MIN_FRAME

    # Dat lai bo theo doi cu tu lan xu ly truoc, tranh mang theo cay cua
    # video cu sang video moi. Khong xoa hay gan None: Ultralytics se dang
    # ky them bo theo doi lan nua, moi khung bi cap nhat hai lan, dem sai.
    for tracker in getattr(getattr(model, "predictor", None), "trackers", None) or []:
        tracker.reset()

    cap, xoay = mo_video(duong_dan_video)
    fps = cap.get(cv2.CAP_PROP_FPS) or 30
    # TANG TOC 1 — bo bot khung: video 30 khung/giay, hai khung lien tiep
    # gan nhu giong het nhau. Chi xu ly khoang 10 khung/giay la du de
    # theo doi, nhanh gap 3 lan. Nguong loc cung giam theo ty le do.
    buoc = max(1, round(fps / config.FPS_XU_LY_VIDEO))
    min_frame = max(2, round(min_frame / buoc))

    # --- LUOT 1: tracking, thu thap hinh hoc ---
    du_lieu_khung = []
    khung_jpg = []          # khung da thu nho, de luot 2 khoi doc lai video
    dem_id = Counter()
    lop_id = defaultdict(Counter)   # ID -> so lan duoc doan la tung loai
    che_phu = []
    # TANG TOC 3 — mot luong phu giai ma video trong luc luong chinh chay
    # mo hinh, hai viec chay song song thay vi lan luot
    hang = queue.Queue(maxsize=8)
    dung = threading.Event()
    doc = threading.Thread(target=_doc_video, args=(cap, buoc, hang, dung, xoay), daemon=True)
    doc.start()
    try:
        while (frame := hang.get()) is not None:
            h, w = frame.shape[:2]
            kq = model.track(frame, persist=True, conf=conf,
                             imgsz=co_anh(h, w, config.CO_ANH_VIDEO),
                             tracker=config.BO_THEO_DOI_VIDEO, verbose=False)[0]
            items, polys = [], []
            if kq.masks is not None:
                polys = [p for p in kq.masks.xy if len(p) >= 3]
            if kq.boxes is not None and kq.boxes.id is not None:
                for i, tid in enumerate(kq.boxes.id.int().tolist()):
                    box = list(map(int, kq.boxes.xyxy[i].tolist()))
                    if not hop_le(box, w, h):
                        continue
                    dem_id[tid] += 1
                    lop_id[tid][model.names[int(kq.boxes.cls[i])]] += 1
                    poly = None
                    if kq.masks is not None and i < len(kq.masks.xy):
                        poly = kq.masks.xy[i].astype(np.int32)
                    items.append({"id": tid, "box": box, "poly": poly})
            du_lieu_khung.append(items)
            che_phu.append(md.do_che_phu(polys, w, h))
            if duong_dan_ra is not None:
                # luu khung (da thu nho) de luot 2 khoi doc lai video
                khung_jpg.append(cv2.imencode(".jpg", frame,
                                              [cv2.IMWRITE_JPEG_QUALITY, 85])[1])
    finally:
        dung.set()
        doc.join()
        cap.release()       # Windows khoa file video neu chua giai phong

    ids_that = {t for t, c in dem_id.items() if c >= min_frame}

    # so thu tu theo luc cay xuat hien lan dau
    so_thu_tu = {}
    for items in du_lieu_khung:
        for it in items:
            if it["id"] in ids_that and it["id"] not in so_thu_tu:
                so_thu_tu[it["id"]] = len(so_thu_tu) + 1

    # so cay hop le trong tung khung hinh, dung de tinh mat do
    dem_moi_khung = [sum(1 for it in items if it["id"] in ids_that)
                     for items in du_lieu_khung]

    thong_tin = {
        "id_tho": len(dem_id),
        "id_sau_loc": len(ids_that),
        "tong_khung_hinh": len(du_lieu_khung),
        "nguong_loc": min_frame,
        "trung_binh_moi_khung": (round(sum(dem_moi_khung) / len(dem_moi_khung), 1)
                                 if dem_moi_khung else 0),
        "che_phu_tb": round(sum(che_phu) / len(che_phu), 1) if che_phu else None,
        "nguong_tin_cay": conf,
        "loai_cay": loai_theo_id(lop_id, ids_that),
    }

    if duong_dan_ra is None or not khung_jpg:
        return len(ids_that), thong_tin, [], dem_moi_khung

    # --- LUOT 2: ve mask len cac khung da luu, ghi video moi ---
    h, w = cv2.imdecode(khung_jpg[0], cv2.IMREAD_COLOR).shape[:2]
    out = cv2.VideoWriter(str(duong_dan_ra), cv2.VideoWriter_fourcc(*"mp4v"),
                          fps / buoc, (w, h))
    tong_khung = len(du_lieu_khung)
    moc_tieu_bieu = ([int(tong_khung * t) for t in (0.15, 0.4, 0.65, 0.9)]
                     if tong_khung > 10 else [])
    khung_tieu_bieu = []
    da_dem = set()
    for idx, jpg in enumerate(khung_jpg):
        frame = cv2.imdecode(jpg, cv2.IMREAD_COLOR)
        items = [{**it, "id": so_thu_tu[it["id"]]}
                 for it in du_lieu_khung[idx] if it["id"] in ids_that]
        da_dem.update(it["id"] for it in items)
        frame = ve.ve_khung_video(frame, items, len(items), len(da_dem),
                                  idx + 1, tong_khung)
        out.write(frame)
        if idx in moc_tieu_bieu:
            khung_tieu_bieu.append(frame.copy())
    out.release()

    return len(ids_that), thong_tin, khung_tieu_bieu, dem_moi_khung

