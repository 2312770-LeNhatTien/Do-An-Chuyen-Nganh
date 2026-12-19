"""
API cho trang web quan tri (thu muc quan_tri_web). Chi tai khoan quan ly.
Quan ly nguoi dung va loai cay dung lai API san co trong tai_khoan.py,
danh_muc.py; o day chi them phan so lieu cua ca he thong.
"""
from fastapi import APIRouter, Depends

import db
from tai_khoan import can_quan_ly

router = APIRouter(tags=["Quản trị"])


@router.get("/he-thong/tong-quan")
def tong_quan(_=Depends(can_quan_ly)):
    return db.tong_quan_he_thong()
