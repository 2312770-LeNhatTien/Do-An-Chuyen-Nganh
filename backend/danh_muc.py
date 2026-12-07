"""
Danh muc: loai cay (kem nguong mat do) va khu vuc trong trot.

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
# KHU VUC
# ---------------------------------------------------------------------------

class KhuVuc(BaseModel):
    ten: str
    loai_rau: str
    dien_tich: float | None = None
    ngay_trong: str | None = None     # YYYY-MM-DD
    ghi_chu: str = ""


def _kiem_tra_khu_vuc(body: KhuVuc):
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


@router.get("/khu-vuc")
def danh_sach_khu_vuc(_=Depends(nguoi_dung_hien_tai)):
    return db.danh_sach_khu_vuc()


@router.get("/khu-vuc/{khu_vuc_id}")
def chi_tiet_khu_vuc(khu_vuc_id: int, _=Depends(nguoi_dung_hien_tai)):
    kv = db.lay_khu_vuc(khu_vuc_id)
    if kv is None:
        raise HTTPException(404, "Không tìm thấy khu vực")
    return kv


@router.get("/khu-vuc/{khu_vuc_id}/dien-bien")
def dien_bien(khu_vuc_id: int, _=Depends(nguoi_dung_hien_tai)):
    """Chuỗi số liệu theo thời gian của một khu vực, để vẽ biểu đồ."""
    return db.dien_bien_khu_vuc(khu_vuc_id)


@router.post("/khu-vuc")
def them_khu_vuc(body: KhuVuc, _=Depends(can_quan_ly)):
    _kiem_tra_khu_vuc(body)
    try:
        moi = db.them_khu_vuc(body.ten, body.loai_rau, body.dien_tich,
                              body.ngay_trong or None, body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Đã có khu vực tên '{body.ten.strip()}'")
    return db.lay_khu_vuc(moi)


@router.put("/khu-vuc/{khu_vuc_id}")
def sua_khu_vuc(khu_vuc_id: int, body: KhuVuc, _=Depends(can_quan_ly)):
    if db.lay_khu_vuc(khu_vuc_id) is None:
        raise HTTPException(404, "Không tìm thấy khu vực")
    _kiem_tra_khu_vuc(body)
    try:
        db.sua_khu_vuc(khu_vuc_id, body.ten, body.loai_rau, body.dien_tich,
                       body.ngay_trong or None, body.ghi_chu.strip())
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Đã có khu vực tên '{body.ten.strip()}'")
    return db.lay_khu_vuc(khu_vuc_id)


@router.delete("/khu-vuc/{khu_vuc_id}")
def xoa_khu_vuc(khu_vuc_id: int, _=Depends(can_quan_ly)):
    """Xoá khu vực cùng toàn bộ lần đo, ảnh và video của nó."""
    if db.lay_khu_vuc(khu_vuc_id) is None:
        raise HTTPException(404, "Không tìm thấy khu vực")
    luu_tep.xoa_tep(db.xoa_khu_vuc(khu_vuc_id))
    return {"ok": True}
