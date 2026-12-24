"""
=============================================================================
 API - UNG DUNG DEM THAN, LA
 Do an chuyen nganh - Khoa Cong nghe Thong tin, Truong Dai hoc Da Lat
=============================================================================

Chay:
    uvicorn main:app --host 0.0.0.0 --port 8000 --reload

Tai lieu API tu sinh:
    http://localhost:8000/docs

CAU TRUC
    main.py        khoi dong, cac API do (anh, video, dem truc tiep)
    tai_khoan.py   dang nhap, phan quyen, quan ly nguoi dung
    danh_muc.py    loai cay (nguong mat do), vuon, khu vuc
    mo_hinh.py     thong tin mo hinh AI cho trang Cai dat
    thong_ke.py    lich su, thong ke, canh bao, bao cao
    dem_cay.py     nhan dien, lay tam, tracking video
    truc_tiep.py   dem truc tiep tu camera
    mat_do.py      mat do, ban do mat do, do che phu
    ve_ket_qua.py  ve mask, so ID, ban do len anh
    luu_tep.py     luu anh / video ket qua
    db.py          co so du lieu SQLite
=============================================================================
"""
import asyncio
import io
import re
import os
import json
import uuid
from datetime import datetime, timedelta
from pathlib import Path

os.environ.setdefault("OPENCV_IO_MAX_IMAGE_PIXELS", str(64_000_000))
import cv2  # noqa: E402
import numpy as np
from fastapi import (Depends, FastAPI, File, Form, HTTPException, UploadFile,
                     WebSocket, WebSocketDisconnect)
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from PIL import Image

import config
import danh_muc
import db
import dem_cay
import luu_tep
import mat_do as md
import mo_hinh
import quan_tri
import tai_khoan
import thong_ke
import truc_tiep
import ve_ket_qua as ve
from tai_khoan import nguoi_dung_hien_tai


app = FastAPI(
    title="API Đếm thân, lá",
    description="Đếm số lượng cây rau và giám sát mật độ phát triển nông sản",
    version="2.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)



@app.middleware("http")
async def chan_som(request, call_next):
    # Tai tep len: kiem tra dang nhap va kich thuoc TRUOC khi doc than yeu cau,
    # khong thi ai cung gui duoc tep rat lon lam day bo nho may chu.
    if "multipart" in request.headers.get("content-type", ""):
        try:
            nguoi_dung_hien_tai(request.headers.get("authorization"),
                                request.query_params.get("token"))
        except HTTPException as e:
            return JSONResponse({"detail": e.detail}, e.status_code)
        dai = request.headers.get("content-length", "")
        if dai.isdigit() and int(dai) > (config.VIDEO_TOI_DA_MB + 1) * 1024 * 1024:
            return JSONResponse({"detail": f"Tệp quá lớn, tối đa {config.VIDEO_TOI_DA_MB} MB"}, 413)
    tl = await call_next(request)
    if request.url.path.startswith("/quan-tri"):
        tl.headers["X-Frame-Options"] = "DENY"
        tl.headers["X-Content-Type-Options"] = "nosniff"
    return tl


app.include_router(tai_khoan.router)
app.include_router(danh_muc.router)
app.include_router(thong_ke.router)
app.include_router(mo_hinh.router)
app.include_router(quan_tri.router)

# Hai doi tuong mo hinh rieng cho anh va video.
#
# LY DO: Ultralytics gan bo theo doi (tracker) vao chinh doi tuong model khi
# goi model.track(). Bo theo doi giu lai khung hinh truoc de so sanh chuyen
# dong. Neu sau do dung CUNG doi tuong do de goi model.predict() tren mot
# tam anh co kich thuoc khac, no van chay bo theo doi va so hai kich thuoc
# khong khop -> OpenCV bao loi assertion va may chu tra ve 500.
#
# Tach hai doi tuong thi trang thai khong lan sang nhau.
model_anh = None
model_video = None
model_anh_2lop = None
model_video_2lop = None

config.THU_MUC_ANH_RA.mkdir(exist_ok=True)
config.THU_MUC_VIDEO_RA.mkdir(exist_ok=True)


@app.on_event("startup")
def khoi_dong():
    global model_anh, model_video, model_anh_2lop, model_video_2lop
    if not config.DUONG_DAN_MODEL.exists():
        raise RuntimeError(
            f"Không tìm thấy mô hình tại {config.DUONG_DAN_MODEL}. "
            "Chép tệp best.pt vào thư mục models/ rồi chạy lại."
        )
    model_anh = dem_cay.nap_mo_hinh()
    model_video = dem_cay.nap_mo_hinh()
    model_anh_2lop = dem_cay.nap_theo_loai("xa_lach")
    model_video_2lop = dem_cay.nap_theo_loai("xa_lach")
    mo_hinh.thiet_bi = dem_cay.ten_mo_hinh(model_anh)
    vua_tao = db.khoi_tao(tai_khoan.bam_mat_khau)
    for ten in db.them_loai_cay_cua_mo_hinh(model_anh.names.values()):
        print(f"Đã thêm loại cây mới từ mô hình: {ten}")
    print(f"Đã nạp mô hình: {dem_cay.ten_mo_hinh(model_anh)}")
    print(f"Cơ sở dữ liệu: {db.DUONG_DAN_DB}")
    if vua_tao:
        tk = config.TAI_KHOAN_BAN_DAU
        print("=" * 60)
        print(f" Đã tạo tài khoản quản lý: {tk['ten_dang_nhap']} / {tk['mat_khau']}")
        print(" Nhớ đổi mật khẩu sau khi đăng nhập lần đầu.")
        print("=" * 60)


# Anh va video ket qua. Ten tep ngau nhien nen de cong khai, app va trinh
# duyet mo truc tiep khong can gan token.
app.mount("/video", StaticFiles(directory=str(config.THU_MUC_VIDEO_RA)),
          name="video")
app.mount("/anh", StaticFiles(directory=str(config.THU_MUC_ANH_RA)),
          name="anh")

# Trang web quan tri: http://<ip>:8000/quan-tri (chi tai khoan quan ly dang nhap duoc)
app.mount("/quan-tri/phong", StaticFiles(directory=str(Path(__file__).parent / "fonts")),
          name="phong_quan_tri")
app.mount("/quan-tri", StaticFiles(directory=str(Path(__file__).parent / "quan_tri_web"),
                                   html=True), name="quan_tri")


# ---------------------------------------------------------------------------
# TIEN ICH
# ---------------------------------------------------------------------------

def _doc_anh(du_lieu: bytes):
    # Xem kich thuoc truoc (chi doc phan dau tep) de chan anh qua nhieu diem anh.
    try:
        with Image.open(io.BytesIO(du_lieu)) as a:
            rong, cao = a.size
    except Exception:
        rong = cao = 0
    if rong * cao > config.ANH_TOI_DA_DIEM:
        raise HTTPException(413, "Ảnh quá lớn, hãy chụp ở độ phân giải thấp hơn")
    try:
        return truc_tiep.doc_jpeg(du_lieu)     # co xu ly huong xoay EXIF
    except Exception:
        anh = cv2.imdecode(np.frombuffer(du_lieu, np.uint8), cv2.IMREAD_COLOR)
        if anh is None:
            raise HTTPException(400, "Không đọc được ảnh. Thử chụp lại.")
        return anh


def _thu_nho_anh(anh):
    """Anh qua lon (vd 4096 x 3072) thi thu nho: mo hinh van chay o 640
    nen khong mat do chinh xac, ma ve va luu ket qua nhanh hon nhieu."""
    h, w = anh.shape[:2]
    f = config.CANH_ANH_TOI_DA / max(h, w)
    if f >= 1:
        return anh
    return cv2.resize(anh, (round(w * f), round(h * f)),
                      interpolation=cv2.INTER_AREA)


async def _doc_tep(tep: UploadFile, toi_da_mb, loai):
    """Doc tep tai len, chan tep rong, tep qua lon va sai loai."""
    kieu = (tep.content_type or "").lower()
    if kieu and not kieu.startswith(loai) and kieu != "application/octet-stream":
        raise HTTPException(400, f"Tệp gửi lên không phải {'ảnh' if loai == 'image' else 'video'}")
    du_lieu = await tep.read()
    if not du_lieu:
        raise HTTPException(400, "Tệp gửi lên bị rỗng")
    if len(du_lieu) > toi_da_mb * 1024 * 1024:
        raise HTTPException(413, f"Tệp quá lớn, tối đa {toi_da_mb} MB")
    return du_lieu


def kiem_tra_dien_tich(che_do, chieu_cao_cm, dien_tich_m2):
    """Kiem tra cach tinh dien tich truoc khi xu ly, sai thi bao loi ngay."""
    if che_do not in ("chieu_cao", "nhap_tay", "khong"):
        raise HTTPException(400, "Cách tính diện tích không hợp lệ")
    if che_do == "chieu_cao" and not (
            config.CHIEU_CAO_MIN_CM <= chieu_cao_cm <= config.CHIEU_CAO_MAX_CM):
        raise HTTPException(400, f"Chiều cao người chụp phải từ "
                                 f"{config.CHIEU_CAO_MIN_CM} đến {config.CHIEU_CAO_MAX_CM} cm")
    if che_do == "nhap_tay" and not (
            config.DIEN_TICH_MIN_M2 <= dien_tich_m2 <= config.DIEN_TICH_MAX_M2):
        raise HTTPException(400, f"Diện tích vùng chụp phải từ "
                                 f"{config.DIEN_TICH_MIN_M2} đến {config.DIEN_TICH_MAX_M2:g} m²")


def kiem_tra_min_frame(min_frame):
    if not 1 <= min_frame <= config.MIN_FRAME_TOI_DA:
        raise HTTPException(400, f"Số khung tối thiểu phải từ 1 đến {config.MIN_FRAME_TOI_DA}")


def kiem_tra_tin_cay(nguong):
    """0 = app khong gui, dung mac dinh."""
    if not nguong:
        return config.CONF_MIN
    if not config.TIN_CAY_MIN <= nguong <= config.TIN_CAY_MAX:
        raise HTTPException(400, f"Ngưỡng tin cậy phải từ {config.TIN_CAY_MIN} "
                                 f"đến {config.TIN_CAY_MAX}")
    return round(nguong, 2)


def _tinh_dien_tich(che_do, chieu_cao_cm, dien_tich_nhap):
    if che_do == "chieu_cao":
        return md.dien_tich_tu_chieu_cao(chieu_cao_cm)
    if che_do == "nhap_tay":
        return dien_tich_nhap if dien_tich_nhap > 0 else None
    return None


def _mo_hinh(loai_rau, video=False):
    """Chon ban 2 lop hay 3 lop theo loai cay cua khu vuc."""
    if dem_cay.dung_ban_3lop(loai_rau["ma"]):
        return model_video if video else model_anh
    return model_video_2lop if video else model_anh_2lop


def _khu_vuc_va_loai_rau(khu_vuc_id, chu_id):
    """
    Lan do thuoc khu vuc nao thi lay loai cay (va nguong) cua khu vuc do.
    Khong chon khu vuc thi dung loai cay dau tien trong danh sach.
    """
    kv_id = None
    if khu_vuc_id not in (None, "", "null"):
        try:
            kv_id = int(khu_vuc_id)
        except (TypeError, ValueError):
            raise HTTPException(400, "Mã khu vực không hợp lệ")
        kv = db.lay_khu_vuc(kv_id, chu_id)
        if kv is None:
            raise HTTPException(400, "Khu vực không còn tồn tại")
        return kv_id, db.lay_loai_rau(kv["loai_rau"])
    lr = db.loai_rau_mac_dinh()
    if lr is None:
        raise HTTPException(400, "Chưa có loại cây nào, quản lý cần thêm trước")
    return None, lr


def _loi_goi_y(mat_do, loai_rau, kv_id, dt):
    """Cau goi y dam / tia de ghi kem vao canh bao."""
    kv = db.lay_khu_vuc(kv_id) if kv_id else None
    gy = md.goi_y(mat_do, loai_rau["mat_do_min"], loai_rau["mat_do_max"],
                  kv["dien_tich"] if kv else None, dt)
    return gy["noi_dung"] if gy and gy["so_cay"] else ""


def _chon_loai_cay(loai_doan, loai_rau, kv_id):
    """
    Uu tien loai cay mo hinh nhan ra, lay nguong mat do theo loai do.
    Tra ve (loai_rau, cau_nhac) - cau nhac them vao cuoi thong bao.
    """
    if not loai_doan or loai_doan == loai_rau["ma"]:
        return loai_rau, ""
    lr = db.lay_loai_rau(loai_doan)
    if lr is None:
        return loai_rau, (f" Loại cây '{loai_doan}' chưa có trong danh mục, "
                          f"tạm tính theo {loai_rau['ten']}.")
    if kv_id is None:
        return lr, ""
    return lr, f" Lưu ý: khu vực này trồng {loai_rau['ten']} nhưng cây đếm được là {lr['ten']}."


@app.get("/thu-nho/{ten_tep}", include_in_schema=False)
def thu_nho(ten_tep: str, rong: int = 240):
    """
    Anh thu nho cho danh sach (lich su, the khu vuc). Tao lan dau roi luu
    lai, lan sau tra thang. Dung cho ca anh cu chua co ban thu nho.
    """
    from fastapi.responses import FileResponse
    rong = max(64, min(rong, 800))
    ten = Path(ten_tep).name                       # chan duong dan ../
    goc = config.THU_MUC_ANH_RA / ten
    if not goc.is_file():
        raise HTTPException(404, "Không có ảnh")
    nho = config.THU_MUC_ANH_RA / "_nho" / f"{rong}_{ten}"
    if not nho.exists():
        nho.parent.mkdir(exist_ok=True)
        anh = cv2.imread(str(goc))
        if anh is None:
            raise HTTPException(404, "Không đọc được ảnh")
        h, w = anh.shape[:2]
        f = rong / max(h, w)
        if f < 1:
            anh = cv2.resize(anh, (round(w * f), round(h * f)),
                             interpolation=cv2.INTER_AREA)
        cv2.imwrite(str(nho), anh, [cv2.IMWRITE_JPEG_QUALITY, 82])
    return FileResponse(nho, media_type="image/jpeg",
                        headers={"Cache-Control": "max-age=604800"})


# ---------------------------------------------------------------------------
# THONG TIN CHUNG
# ---------------------------------------------------------------------------

@app.get("/")
def trang_chu():
    return {
        "ten": "API Đếm thân, lá",
        "trang_thai": "đang chạy",
        "phien_ban": app.version,
        "mo_hinh": config.DUONG_DAN_MODEL.name,
        "tai_lieu": "/docs",
    }


@app.get("/cau-hinh")
def cau_hinh():
    """Thông tin app cần trước khi đăng nhập (mã client Google)."""
    return {"google_client_id": config.GOOGLE_CLIENT_ID,
            "co_google": bool(config.GOOGLE_CLIENT_ID)}


# ---------------------------------------------------------------------------
# DEM TREN ANH
# ---------------------------------------------------------------------------

@app.post("/dem-anh", tags=["Đo"])
async def dem_anh(
    anh: UploadFile = File(...),
    khu_vuc_id: str = Form(""),
    che_do_dien_tich: str = Form("chieu_cao"),
    chieu_cao_nguoi_cm: float = Form(165.0),
    dien_tich_m2: float = Form(0.0),
    nguong_tin_cay: float = Form(0.0),
    ghi_chu: str = Form(""),
    ma_phien: str = Form(""),
    thoi_diem: str = Form(""),
    nd=Depends(nguoi_dung_hien_tai),
):
    """Đếm cây, nhận diện loại cây, tính mật độ, độ che phủ, bản đồ mật độ và lưu kết quả.

    App đếm offline rồi gửi lại khi có mạng thì kèm ma_phien (mã riêng của lần
    đo) và thoi_diem (giờ chụp). Gửi lại lần nữa vẫn chỉ có một lần đo.
    """
    ma = _kiem_tra_ma_phien(ma_phien)
    da_co = _lan_do_da_gui(ma, nd["id"])
    if da_co:
        return da_co
    luc_chup = _kiem_tra_thoi_diem(thoi_diem)
    if model_anh is None:
        raise HTTPException(503, "Mô hình chưa sẵn sàng")
    kiem_tra_dien_tich(che_do_dien_tich, chieu_cao_nguoi_cm, dien_tich_m2)
    conf = kiem_tra_tin_cay(nguong_tin_cay)
    kv_id, loai_rau = _khu_vuc_va_loai_rau(khu_vuc_id, nd["id"])
    anh_bgr = _thu_nho_anh(_doc_anh(await _doc_tep(anh, config.ANH_TOI_DA_MB, "image")))
    dt = _tinh_dien_tich(che_do_dien_tich, chieu_cao_nguoi_cm, dien_tich_m2)

    # Suy luan va ve anh mat vai giay voi anh lon, chay o luong rieng de
    # may chu van phuc vu cac yeu cau khac (vd dang dem truc tiep).
    return await asyncio.to_thread(
        _xu_ly_anh, anh_bgr, dt, kv_id, loai_rau, nd["id"], ghi_chu, conf,
        ma, luc_chup)


def _kiem_tra_ma_phien(ma):
    """Ma do app tao: 12 ky tu hex. Con dung de dat ten tep nen phai kiem tra."""
    if not ma:
        return None
    if not re.fullmatch(r"[0-9a-f]{12}", ma):
        raise HTTPException(400, "Mã lần đo không hợp lệ")
    return ma


def _lan_do_da_gui(ma, nguoi_do_id):
    """Lan do offline da gui len roi (mang chap chon, app gui lai) thi tra lai."""
    if not ma:
        return None
    return db.lan_do_theo_ma(ma, nguoi_do_id)


def _kiem_tra_thoi_diem(td):
    """Gio chup cua lan do offline: khong o tuong lai, khong qua 60 ngay."""
    if not td:
        return None
    try:
        t = datetime.fromisoformat(td).replace(tzinfo=None)
    except ValueError:
        raise HTTPException(400, "Thời điểm chụp không hợp lệ")
    bay_gio = datetime.now()
    if t > bay_gio + timedelta(minutes=10) or t < bay_gio - timedelta(days=60):
        raise HTTPException(400, "Thời điểm chụp không hợp lệ")
    return t.isoformat(timespec="seconds")


def _xu_ly_anh(anh_bgr, dt, kv_id, loai_rau, nguoi_do_id, ghi_chu, conf,
               ma=None, luc_chup=None):
    h, w = anh_bgr.shape[:2]
    items, polys_tat_ca = dem_cay.dem_tren_anh(_mo_hinh(loai_rau), anh_bgr, conf)
    so_cay = len(items)
    loai_rau, nhac = _chon_loai_cay(
        dem_cay.loai_nhieu_nhat([it["lop"] for it in items]), loai_rau, kv_id)
    che_phu = md.do_che_phu(polys_tat_ca, w, h)

    mat_do = md.tinh_mat_do(so_cay, dt)
    dg = md.danh_gia(mat_do, loai_rau)
    ban_do = md.ban_do_mat_do([it["tam"] for it in items], w, h, dt, loai_rau)

    ma = ma or uuid.uuid4().hex[:12]
    anh_kq = luu_tep.luu_anh(ve.ve_anh_ket_qua(anh_bgr, items, so_cay, che_phu),
                             f"{ma}_cay.jpg")
    anh_bd = (luu_tep.luu_anh(ve.ve_ban_do(anh_bgr, ban_do, loai_rau, items),
                              f"{ma}_bando.jpg")
              if ban_do else None)

    lan_do_id = db.luu_lan_do({
        "ma_phien": ma,
        "thoi_diem": luc_chup or db.bay_gio(),
        "khu_vuc_id": kv_id,
        "nguoi_do_id": nguoi_do_id,
        "loai_rau": loai_rau["ma"],
        "nguon": "anh",
        "so_cay": so_cay,
        "dien_tich": round(dt, 3) if dt else None,
        "mat_do": round(mat_do, 1) if mat_do is not None else None,
        "do_che_phu": che_phu,
        "trang_thai": dg["trang_thai"],
        "thong_bao": dg["thong_bao"] + nhac,
        "goi_y": _loi_goi_y(mat_do, loai_rau, kv_id, dt),
        "ghi_chu": (ghi_chu or "").strip(),
        "anh_ket_qua": anh_kq,
        "anh_ban_do": anh_bd,
        "chi_tiet": ({"ti_le_vung": ban_do["ti_le"]} if ban_do else {})
                    | {"nguong_tin_cay": conf},
    })
    return db.lay_lan_do(lan_do_id)


# ---------------------------------------------------------------------------
# DEM CA KHU VUC (VIDEO VA DEM TRUC TIEP)
# ---------------------------------------------------------------------------

def _luu_ket_qua_ca_khu_vuc(ma, nguon, so_cay, thong_tin, khung_tieu_bieu,
                            dem_moi_khung, ra, *, nguoi_do_id, khu_vuc_id,
                            loai_rau, che_do_dien_tich="chieu_cao",
                            chieu_cao_nguoi_cm=165.0, dien_tich_m2=0.0,
                            ghi_chu="", luc_chup=None):
    """
    Tinh mat do trung binh va mat do tung doan, luu vao co so du lieu.
    Dung chung cho video quay san va dem truc tiep - ca hai deu dem ca khu
    vuc bang tracking.

    MAT DO KHI CAMERA DI CHUYEN
    Tong so cay khong ung voi mot dien tich co dinh. Nhung neu giu do cao
    khong doi thi MOI KHUNG HINH ung voi cung mot dien tich, nen:
        mat do trung binh = trung binh so cay moi khung / dien tich khung
    """
    loai_rau, nhac = _chon_loai_cay(thong_tin.get("loai_cay"), loai_rau, khu_vuc_id)
    dt = _tinh_dien_tich(che_do_dien_tich, chieu_cao_nguoi_cm, dien_tich_m2)
    mat_do_tb = md.tinh_mat_do(thong_tin["trung_binh_moi_khung"], dt)
    dg = md.danh_gia(mat_do_tb, loai_rau)
    thong_tin["mat_do_theo_doan"] = md.mat_do_theo_doan(dem_moi_khung, dt,
                                                        loai_rau)

    thong_bao = (f"Đếm được {so_cay} cây trên cả khu vực. {dg['thong_bao']}"
                 if mat_do_tb is not None
                 else f"Đếm được {so_cay} cây trên cả khu vực") + nhac

    video = None
    if ra is not None and ra.exists():
        luu_tep.chuyen_h264(ra)
        video = luu_tep.duong_dan_video(ra.name)
    khung = [luu_tep.luu_anh(k, f"{ma}_khung{i + 1}.jpg", 80)
             for i, k in enumerate(khung_tieu_bieu)]

    lan_do_id = db.luu_lan_do({
        "ma_phien": ma,
        "thoi_diem": luc_chup or db.bay_gio(),
        "khu_vuc_id": khu_vuc_id,
        "nguoi_do_id": nguoi_do_id,
        "loai_rau": loai_rau["ma"],
        "nguon": nguon,
        "so_cay": so_cay,
        "dien_tich": round(dt, 3) if dt else None,
        "mat_do": round(mat_do_tb, 1) if mat_do_tb is not None else None,
        "do_che_phu": thong_tin.get("che_phu_tb"),
        "trang_thai": dg["trang_thai"],
        "thong_bao": thong_bao,
        "goi_y": _loi_goi_y(mat_do_tb, loai_rau, khu_vuc_id, dt),
        "ghi_chu": (ghi_chu or "").strip(),
        "video": video,
        "khung_tieu_bieu": khung,
        "chi_tiet": thong_tin,
    })
    return db.lay_lan_do(lan_do_id)


def _doc_duoc_video(duong_dan):
    cap = cv2.VideoCapture(str(duong_dan))
    ok, _ = cap.read()
    cap.release()
    return ok


@app.post("/dem-video", tags=["Đo"])
async def dem_video(
    video: UploadFile = File(...),
    khu_vuc_id: str = Form(""),
    che_do_dien_tich: str = Form("chieu_cao"),
    chieu_cao_nguoi_cm: float = Form(165.0),
    dien_tich_m2: float = Form(0.0),
    min_frame: int = Form(config.MIN_FRAME),
    nguong_tin_cay: float = Form(0.0),
    ghi_chu: str = Form(""),
    ma_phien: str = Form(""),
    thoi_diem: str = Form(""),
    nd=Depends(nguoi_dung_hien_tai),
):
    """Đếm cây trên video quay sẵn bằng tracking, xuất video có tô mask và số ID.

    Video quay lúc không có mạng thì app gửi kèm ma_phien và thoi_diem như ảnh.
    """
    ma = _kiem_tra_ma_phien(ma_phien)
    da_co = _lan_do_da_gui(ma, nd["id"])
    if da_co:
        return da_co
    luc_chup = _kiem_tra_thoi_diem(thoi_diem)
    if model_video is None:
        raise HTTPException(503, "Mô hình chưa sẵn sàng")
    kiem_tra_dien_tich(che_do_dien_tich, chieu_cao_nguoi_cm, dien_tich_m2)
    kiem_tra_min_frame(min_frame)
    conf = kiem_tra_tin_cay(nguong_tin_cay)
    kv_id, loai_rau = _khu_vuc_va_loai_rau(khu_vuc_id, nd["id"])

    ma = ma or uuid.uuid4().hex[:12]
    tam = config.THU_MUC_VIDEO_RA / f"goc_{ma}.mp4"
    ra = config.THU_MUC_VIDEO_RA / f"ketqua_{ma}.mp4"
    tam.write_bytes(await _doc_tep(video, config.VIDEO_TOI_DA_MB, "video"))
    if not _doc_duoc_video(tam):
        tam.unlink(missing_ok=True)
        raise HTTPException(400, "Không đọc được video. Thử quay lại hoặc chọn video khác.")

    try:
        so_cay, thong_tin, khung_tb, dem_moi_khung = await asyncio.to_thread(
            dem_cay.xu_ly_video, _mo_hinh(loai_rau, True), str(tam), ra, conf, min_frame)
    finally:
        tam.unlink(missing_ok=True)

    return await asyncio.to_thread(
        _luu_ket_qua_ca_khu_vuc, ma, "video", so_cay, thong_tin, khung_tb,
        dem_moi_khung, ra, nguoi_do_id=nd["id"], khu_vuc_id=kv_id,
        loai_rau=loai_rau, che_do_dien_tich=che_do_dien_tich,
        chieu_cao_nguoi_cm=chieu_cao_nguoi_cm, dien_tich_m2=dien_tich_m2,
        ghi_chu=ghi_chu, luc_chup=luc_chup)


@app.post("/dem-truc-tiep-offline", tags=["Đo"])
async def dem_truc_tiep_offline(
    ma_phien: str = Form(...),
    thoi_diem: str = Form(""),
    so_cay: int = Form(...),
    trung_binh_moi_khung: float = Form(...),
    loai_cay: str = Form(""),
    che_phu: float = Form(-1),
    khu_vuc_id: str = Form(""),
    che_do_dien_tich: str = Form("chieu_cao"),
    chieu_cao_nguoi_cm: float = Form(165.0),
    dien_tich_m2: float = Form(0.0),
    anh: UploadFile | None = File(None),
    nd=Depends(nguoi_dung_hien_tai),
):
    """Lưu kết quả quét trực tiếp app đếm trên điện thoại lúc không có mạng.

    Không có video nên máy chủ không đếm lại được, chỉ lưu số liệu app gửi lên
    và tự đánh giá thưa / vừa / dày theo ngưỡng của khu vực.
    """
    ma = _kiem_tra_ma_phien(ma_phien)
    if ma is None:
        raise HTTPException(400, "Thiếu mã lần đo")
    da_co = _lan_do_da_gui(ma, nd["id"])
    if da_co:
        return da_co
    luc_chup = _kiem_tra_thoi_diem(thoi_diem)
    _kiem_tra_so_lieu_offline(so_cay, trung_binh_moi_khung)
    kiem_tra_dien_tich(che_do_dien_tich, chieu_cao_nguoi_cm, dien_tich_m2)
    anh_bgr = None
    if anh is not None and anh.filename:
        anh_bgr = _thu_nho_anh(_doc_anh(await _doc_tep(anh, config.ANH_TOI_DA_MB, "image")))
    return await asyncio.to_thread(
        _luu_truc_tiep_offline, ma=ma, luc_chup=luc_chup, so_cay=so_cay,
        trung_binh=trung_binh_moi_khung, loai_cay=loai_cay, che_phu=che_phu,
        khu_vuc_id=khu_vuc_id, anh_bgr=anh_bgr, nguoi_do_id=nd["id"],
        che_do_dien_tich=che_do_dien_tich,
        chieu_cao_nguoi_cm=chieu_cao_nguoi_cm, dien_tich_m2=dien_tich_m2)


def _kiem_tra_so_lieu_offline(so_cay, trung_binh):
    if not (0 <= so_cay <= 10000) or not (0 <= trung_binh <= 1000):
        raise HTTPException(400, "Số liệu đếm không hợp lệ")


def _luu_truc_tiep_offline(*, ma, luc_chup, so_cay, trung_binh, loai_cay, che_phu,
                           khu_vuc_id, anh_bgr, nguoi_do_id, che_do_dien_tich,
                           chieu_cao_nguoi_cm, dien_tich_m2):
    kv_id, loai_rau = _khu_vuc_va_loai_rau(khu_vuc_id, nguoi_do_id)
    thong_tin = {"trung_binh_moi_khung": trung_binh,
                 "loai_cay": loai_cay or None,
                 "dem_tren_dien_thoai": True}
    if 0 <= che_phu <= 100:      # app ban cu khong gui thi bo trong
        thong_tin["che_phu_tb"] = round(che_phu, 1)
    khung = [anh_bgr] if anh_bgr is not None else []
    return _luu_ket_qua_ca_khu_vuc(
        ma, "truc_tiep", so_cay, thong_tin, khung, [], None,
        nguoi_do_id=nguoi_do_id, khu_vuc_id=kv_id, loai_rau=loai_rau,
        che_do_dien_tich=che_do_dien_tich,
        chieu_cao_nguoi_cm=chieu_cao_nguoi_cm, dien_tich_m2=dien_tich_m2,
        ghi_chu="Đếm trên điện thoại lúc không có mạng", luc_chup=luc_chup)


def _doc_cai_dat_quet(lenh):
    """Doc va kiem tra thong so app gui kem lenh bat_dau."""
    try:
        cd = {
            "che_do_dien_tich": str(lenh.get("che_do_dien_tich") or "chieu_cao"),
            "chieu_cao_nguoi_cm": float(lenh.get("chieu_cao_nguoi_cm") or 165),
            "dien_tich_m2": float(lenh.get("dien_tich_m2") or 0),
            "min_frame": int(lenh.get("min_frame") or config.MIN_FRAME_TRUC_TIEP),
            "ghi_chu": str(lenh.get("ghi_chu") or ""),
            "nguong_tin_cay": float(lenh.get("nguong_tin_cay") or 0),
        }
    except (TypeError, ValueError):
        raise HTTPException(400, "Thông số đếm trực tiếp không hợp lệ")
    cd["nguong_tin_cay"] = kiem_tra_tin_cay(cd["nguong_tin_cay"])
    kiem_tra_dien_tich(cd["che_do_dien_tich"], cd["chieu_cao_nguoi_cm"],
                       cd["dien_tich_m2"])
    kiem_tra_min_frame(cd["min_frame"])
    return cd


@app.websocket("/ws/truc-tiep")
async def dem_truc_tiep(ws: WebSocket):
    """
    Đếm cây trực tiếp khi lia camera dọc khu vực.

    Kết nối: ws://<máy chủ>/ws/truc-tiep?token=<mã đăng nhập>

    Trình tự trao đổi với app:
      1. App gửi chữ JSON  {"lenh": "bat_dau", "khu_vuc_id": ...,
                            "che_do_dien_tich": ..., "chieu_cao_nguoi_cm": ...,
                            "dien_tich_m2": ...}
         Máy chủ trả       {"loai": "san_sang", "min_frame": ...}
      2. App gửi từng khung hình dạng JPEG (dữ liệu nhị phân).
         Mỗi khung máy chủ trả {"loai": "khung", "tong": ..., "cay": [...],
                                "ten_loai_cay": loại cây nhận ra đến lúc đó}
      3. App gửi {"lenh": "ket_thuc"} khi người dùng bấm Dừng.
         Máy chủ lưu kết quả, trả {"loai": "ket_qua", ...} giống một lần đo.

    Ngắt kết nối giữa chừng (chưa gửi ket_thuc) thì bỏ, không lưu gì.
    """
    await ws.accept()
    nd = tai_khoan.nguoi_dung_tu_token(ws.query_params.get("token"))
    if nd is None:
        await ws.send_json({"loai": "loi", "het_phien": True,
                            "noi_dung": "Phiên đăng nhập đã hết, hãy đăng nhập lại"})
        await ws.close()
        return

    phien = None
    cai_dat = {}
    kv_id, loai_rau = None, None
    ten_loai = {}       # ma loai cay -> ten, khoi hoi CSDL moi khung

    try:
        while True:
            msg = await ws.receive()
            if msg["type"] == "websocket.disconnect":
                break

            # --- khung hinh ---
            if msg.get("bytes") is not None:
                if phien is None:
                    await ws.send_json({"loai": "loi",
                                        "noi_dung": "Chưa gửi lệnh bắt đầu"})
                    continue
                if len(msg["bytes"]) > config.KHUNG_TOI_DA_MB * 1024 * 1024:
                    await ws.send_json({"loai": "loi",
                                        "noi_dung": "Khung hình quá lớn"})
                    continue
                try:
                    # Chay mo hinh o luong rieng de may chu khong bi dung
                    # trong luc suy luan.
                    kq = await asyncio.to_thread(phien.xu_ly, msg["bytes"])
                except Exception as e:
                    await ws.send_json({"loai": "loi",
                                        "noi_dung": f"Không xử lý được khung hình: {e}"})
                    continue
                # doi ma loai cay mo hinh nhan ra thanh ten de app hien
                ma_loai = kq.pop("loai_cay")
                if ma_loai and ma_loai not in ten_loai:
                    lr = db.lay_loai_rau(ma_loai)
                    ten_loai[ma_loai] = lr["ten"] if lr else None
                kq["ten_loai_cay"] = ten_loai.get(ma_loai) or loai_rau["ten"]
                await ws.send_json({"loai": "khung", **kq})
                continue

            # --- lenh dang chu ---
            if msg.get("text") is None:
                continue
            try:
                lenh = json.loads(msg["text"])
            except ValueError:
                continue

            if lenh.get("lenh") == "bat_dau":
                # Kiem tra thong so ngay tu dau. De den luc bam Dung moi
                # phat hien sai thi mat trang ca lan quet.
                try:
                    cai_dat = _doc_cai_dat_quet(lenh)
                    kv_id, loai_rau = _khu_vuc_va_loai_rau(lenh.get("khu_vuc_id"),
                                                           nd["id"])
                except HTTPException as e:
                    await ws.send_json({"loai": "loi", "noi_dung": e.detail})
                    break
                phien = await asyncio.to_thread(
                    truc_tiep.PhienDem, cai_dat["min_frame"],
                    cai_dat["nguong_tin_cay"], loai_rau["ma"])
                await ws.send_json({"loai": "san_sang",
                                    "min_frame": phien.min_frame,
                                    "ten_loai_cay": loai_rau["ten"]})

            elif lenh.get("lenh") == "ket_thuc":
                if phien is None or phien.tong_khung == 0:
                    await ws.send_json({"loai": "loi",
                                        "noi_dung": "Chưa có khung hình nào"})
                    break
                ma = uuid.uuid4().hex[:12]
                ra = config.THU_MUC_VIDEO_RA / f"tructiep_{ma}.mp4"
                so_cay, thong_tin, khung_tb, dem_moi_khung = \
                    await asyncio.to_thread(phien.ket_thuc, ra)
                ket_qua = await asyncio.to_thread(
                    _luu_ket_qua_ca_khu_vuc, ma, "truc_tiep", so_cay,
                    thong_tin, khung_tb, dem_moi_khung, ra,
                    nguoi_do_id=nd["id"], khu_vuc_id=kv_id, loai_rau=loai_rau,
                    che_do_dien_tich=cai_dat["che_do_dien_tich"],
                    chieu_cao_nguoi_cm=cai_dat["chieu_cao_nguoi_cm"],
                    dien_tich_m2=cai_dat["dien_tich_m2"],
                    ghi_chu=cai_dat["ghi_chu"])
                await ws.send_json({"loai": "ket_qua", **ket_qua})
                break
    except WebSocketDisconnect:
        pass
    except Exception as e:
        # App tat giua chung, mat Wi-Fi... -> bo phien nay, khong lam sap may chu
        print(f"Phiên đếm trực tiếp kết thúc bất thường: {e!r}")
    finally:
        try:
            await ws.close()
        except Exception:
            pass
