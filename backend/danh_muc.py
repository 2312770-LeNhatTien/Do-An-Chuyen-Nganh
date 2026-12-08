"""
Danh muc: loai cay (kem nguong mat do), vuon va khu vuc trong trot.

Loai cay dung chung cho moi nguoi (gan voi cac lop mo hinh nhan ra), chi
quan ly sua. Vuon va khu vuc la cua rieng tung nguoi: ai dang nhap cung la
chu vuon cua minh, chi thay va sua vuon cua minh.

Nguong mat do truoc day nam cung trong config.py, muon doi phai sua code
va khoi dong lai may chu. Nay luu trong co so du lieu, tai khoan quan ly
chinh ngay trong app ("nguong canh bao co the cau hinh").
"""
import sqlite3
from datetime import date

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

import db
import luu_tep
from tai_khoan import can_quan_ly, nguoi_dung_hien_tai

router = APIRouter(tags=["Danh mục"])


# ---------------------------------------------------------------------------
# LOAI RAU
# ---------------------------------------------------------------------------

class LoaiRau(BaseModel):
    ten: str
    mat_do_min: float
    mat_do_max: float
    ghi_chu: str = ""


def _kiem_tra_loai_rau(body: LoaiRau):
    if not body.ten.strip():
        raise HTTPException(400, "Chưa nhập tên loại cây")
    if len(body.ten.strip()) > 50:
        raise HTTPException(400, "Tên loại cây dài quá 50 ký tự")
    if body.mat_do_min <= 0 or body.mat_do_max <= 0:
        raise HTTPException(400, "Mật độ phải lớn hơn 0")
    if body.mat_do_max > 400:
        raise HTTPException(400, "Mật độ cao nhất không quá 400 cây/m²")
    if body.mat_do_min >= body.mat_do_max:
        raise HTTPException(400, "Mật độ thấp nhất phải nhỏ hơn mật độ cao nhất")


@router.get("/loai-rau")
def danh_sach_loai_rau(_=Depends(nguoi_dung_hien_tai)):
    return db.danh_sach_loai_rau()


@router.post("/loai-rau")
def them_loai_rau(body: LoaiRau, _=Depends(can_quan_ly)):
    _kiem_tra_loai_rau(body)
    try:
        ma = db.them_loai_rau(body.ten, body.mat_do_min, body.mat_do_max,
                              body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Đã có loại cây tên '{body.ten.strip()}'")
    return db.lay_loai_rau(ma)


@router.put("/loai-rau/{ma}")
def sua_loai_rau(ma: str, body: LoaiRau, _=Depends(can_quan_ly)):
    if db.lay_loai_rau(ma) is None:
        raise HTTPException(404, "Không tìm thấy loại cây")
    _kiem_tra_loai_rau(body)
    try:
        db.sua_loai_rau(ma, body.ten, body.mat_do_min, body.mat_do_max,
                        body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Đã có loại cây tên '{body.ten.strip()}'")
    return db.lay_loai_rau(ma)


@router.delete("/loai-rau/{ma}")
def xoa_loai_rau(ma: str, _=Depends(can_quan_ly)):
    lr = next((x for x in db.danh_sach_loai_rau() if x["ma"] == ma), None)
    if lr is None:
        raise HTTPException(404, "Không tìm thấy loại cây")
    if lr["so_khu_vuc"] > 0:
        raise HTTPException(400, f"Còn {lr['so_khu_vuc']} khu vực đang trồng "
                                 f"{lr['ten']}. Đổi loại cây của các khu vực đó trước.")
    db.xoa_loai_rau(ma)
    return {"ok": True}


# ---------------------------------------------------------------------------
# VUON
# ---------------------------------------------------------------------------

class Vuon(BaseModel):
    ten: str
    dia_chi: str = ""
    ghi_chu: str = ""


def _kiem_tra_vuon(body: Vuon):
    if not body.ten.strip():
        raise HTTPException(400, "Chưa nhập tên vườn")
    if len(body.ten.strip()) > 60:
        raise HTTPException(400, "Tên vườn dài quá 60 ký tự")


def _vuon_cua_toi(vuon_id, nd):
    v = db.lay_vuon(vuon_id, nd["id"])
    if v is None:
        raise HTTPException(404, "Không tìm thấy vườn")
    return v


@router.get("/vuon")
def danh_sach_vuon(nd=Depends(nguoi_dung_hien_tai)):
    return db.danh_sach_vuon(nd["id"])


@router.post("/vuon")
def them_vuon(body: Vuon, nd=Depends(nguoi_dung_hien_tai)):
    _kiem_tra_vuon(body)
    try:
        moi = db.them_vuon(nd["id"], body.ten, body.dia_chi.strip(),
                           body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Bạn đã có vườn tên '{body.ten.strip()}'")
    return db.lay_vuon(moi, nd["id"])


@router.put("/vuon/{vuon_id}")
def sua_vuon(vuon_id: int, body: Vuon, nd=Depends(nguoi_dung_hien_tai)):
    _vuon_cua_toi(vuon_id, nd)
    _kiem_tra_vuon(body)
    try:
        db.sua_vuon(vuon_id, body.ten, body.dia_chi.strip(), body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Bạn đã có vườn tên '{body.ten.strip()}'")
    return db.lay_vuon(vuon_id, nd["id"])


@router.delete("/vuon/{vuon_id}")
def xoa_vuon(vuon_id: int, nd=Depends(nguoi_dung_hien_tai)):
    """Xoá vườn cùng mọi khu vực, lần đo, ảnh và video bên trong."""
    _vuon_cua_toi(vuon_id, nd)
    luu_tep.xoa_tep(db.xoa_vuon(vuon_id))
    return {"ok": True}


# ---------------------------------------------------------------------------
# KHU VUC
# ---------------------------------------------------------------------------

class KhuVuc(BaseModel):
    ten: str
    loai_rau: str
    vuon_id: int | None = None        # khong gui thi dua vao vuon dau tien
    dien_tich: float | None = None
    ngay_trong: str | None = None     # YYYY-MM-DD
    ghi_chu: str = ""


def _kiem_tra_khu_vuc(body: KhuVuc, nd):
    if not body.ten.strip():
        raise HTTPException(400, "Chưa nhập tên khu vực")
    if len(body.ten.strip()) > 50:
        raise HTTPException(400, "Tên khu vực dài quá 50 ký tự")
    if db.lay_loai_rau(body.loai_rau) is None:
        raise HTTPException(400, "Loại cây không có trong danh sách")
    if body.dien_tich is not None and body.dien_tich <= 0:
        raise HTTPException(400, "Diện tích phải lớn hơn 0")
    if body.ngay_trong:
        try:
            ngay = date.fromisoformat(body.ngay_trong)
        except ValueError:
            raise HTTPException(400, "Ngày trồng không hợp lệ")
        if ngay > date.today():
            raise HTTPException(400, "Ngày trồng không được sau hôm nay")
    if body.vuon_id is None:
        ds = db.danh_sach_vuon(nd["id"])
        if not ds:
            raise HTTPException(400, "Hãy tạo vườn trước rồi mới thêm khu vực")
        return ds[0]["id"]
    if db.lay_vuon(body.vuon_id, nd["id"]) is None:
        raise HTTPException(400, "Vườn không tồn tại")
    return body.vuon_id


def khu_vuc_cua_toi(khu_vuc_id, nd):
    kv = db.lay_khu_vuc(khu_vuc_id, nd["id"])
    if kv is None:
        raise HTTPException(404, "Không tìm thấy khu vực")
    return kv


@router.get("/khu-vuc")
def danh_sach_khu_vuc(vuon_id: int | None = None,
                      nd=Depends(nguoi_dung_hien_tai)):
    return db.danh_sach_khu_vuc(nd["id"], vuon_id)


@router.get("/khu-vuc/{khu_vuc_id}")
def chi_tiet_khu_vuc(khu_vuc_id: int, nd=Depends(nguoi_dung_hien_tai)):
    return khu_vuc_cua_toi(khu_vuc_id, nd)


@router.get("/khu-vuc/{khu_vuc_id}/dien-bien")
def dien_bien(khu_vuc_id: int, nd=Depends(nguoi_dung_hien_tai)):
    """Chuỗi số liệu theo thời gian của một khu vực, để vẽ biểu đồ."""
    khu_vuc_cua_toi(khu_vuc_id, nd)
    return db.dien_bien_khu_vuc(khu_vuc_id)


@router.post("/khu-vuc")
def them_khu_vuc(body: KhuVuc, nd=Depends(nguoi_dung_hien_tai)):
    vuon_id = _kiem_tra_khu_vuc(body, nd)
    try:
        moi = db.them_khu_vuc(nd["id"], vuon_id, body.ten, body.loai_rau,
                              body.dien_tich, body.ngay_trong or None,
                              body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Vườn này đã có khu vực tên '{body.ten.strip()}'")
    return db.lay_khu_vuc(moi)


@router.put("/khu-vuc/{khu_vuc_id}")
def sua_khu_vuc(khu_vuc_id: int, body: KhuVuc, nd=Depends(nguoi_dung_hien_tai)):
    kv = khu_vuc_cua_toi(khu_vuc_id, nd)
    if body.vuon_id is None:
        body.vuon_id = kv["vuon_id"]
    vuon_id = _kiem_tra_khu_vuc(body, nd)
    try:
        db.sua_khu_vuc(khu_vuc_id, vuon_id, body.ten, body.loai_rau,
                       body.dien_tich, body.ngay_trong or None,
                       body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Vườn này đã có khu vực tên '{body.ten.strip()}'")
    return db.lay_khu_vuc(khu_vuc_id)


@router.delete("/khu-vuc/{khu_vuc_id}")
def xoa_khu_vuc(khu_vuc_id: int, nd=Depends(nguoi_dung_hien_tai)):
    """Xoá khu vực cùng toàn bộ lần đo, ảnh và video của nó."""
    khu_vuc_cua_toi(khu_vuc_id, nd)
    luu_tep.xoa_tep(db.xoa_khu_vuc(khu_vuc_id))
    return {"ok": True}
