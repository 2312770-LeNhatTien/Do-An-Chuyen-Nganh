"""
Lich su do, thong ke, canh bao va bao cao.
"""
import csv
import io
from datetime import date, datetime

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import Response, StreamingResponse
from pydantic import BaseModel

import bao_cao
import db
import luu_tep
from tai_khoan import nguoi_dung_hien_tai

router = APIRouter(tags=["Thống kê"])

TEN_TRANG_THAI = {"day": "Trồng dày", "thua": "Trồng thưa",
                  "dat": "Mật độ vừa", "chua_ro": "Chưa rõ"}
TEN_NGUON = {"anh": "Ảnh", "video": "Video", "truc_tiep": "Đếm trực tiếp"}


# ---------------------------------------------------------------------------
# LICH SU
# ---------------------------------------------------------------------------

@router.get("/lan-do")
def lich_su(khu_vuc_id: int | None = None, gioi_han: int = 100,
            tu_ngay: str | None = None, den_ngay: str | None = None,
            nguon: str | None = None, vuon_id: int | None = None,
            nd=Depends(nguoi_dung_hien_tai)):
    gioi_han = max(1, min(gioi_han, 1000))     # chan gioi_han am hoac qua lon
    return db.lay_lich_su(nd["id"], khu_vuc_id, gioi_han, tu_ngay, den_ngay,
                          nguon, vuon_id)


def _lan_do_cua_toi(lan_do_id, nd):
    ld = db.lay_lan_do(lan_do_id, nd["id"])
    if ld is None:
        raise HTTPException(404, "Không tìm thấy lần đo")
    return ld


@router.get("/lan-do/{lan_do_id}")
def chi_tiet_lan_do(lan_do_id: int, nd=Depends(nguoi_dung_hien_tai)):
    return _lan_do_cua_toi(lan_do_id, nd)


class SuaLanDo(BaseModel):
    khu_vuc_id: int | None = None
    ghi_chu: str = ""


@router.put("/lan-do/{lan_do_id}")
def sua_lan_do(lan_do_id: int, body: SuaLanDo, nd=Depends(nguoi_dung_hien_tai)):
    """Đổi khu vực (lỡ chọn nhầm) và ghi chú vị trí đo, vd "Luống 1 - giữa"."""
    _lan_do_cua_toi(lan_do_id, nd)
    if body.khu_vuc_id is not None and db.lay_khu_vuc(body.khu_vuc_id, nd["id"]) is None:
        raise HTTPException(400, "Khu vực không tồn tại")
    ghi_chu = body.ghi_chu.strip()
    if len(ghi_chu) > 200:
        raise HTTPException(400, "Ghi chú dài quá 200 ký tự")
    db.sua_lan_do(lan_do_id, body.khu_vuc_id, ghi_chu)
    return db.lay_lan_do(lan_do_id)


@router.delete("/lan-do/{lan_do_id}")
def xoa_lan_do(lan_do_id: int, nd=Depends(nguoi_dung_hien_tai)):
    """Chủ vườn xoá lần đo của mình."""
    _lan_do_cua_toi(lan_do_id, nd)
    luu_tep.xoa_tep(db.xoa_lan_do(lan_do_id))
    return {"ok": True}


# ---------------------------------------------------------------------------
# THONG KE VA CANH BAO
# ---------------------------------------------------------------------------

@router.get("/thong-ke")
def thong_ke(nd=Depends(nguoi_dung_hien_tai)):
    return db.thong_ke_chung(nd["id"])


@router.get("/canh-bao")
def canh_bao(chi_chua_xem: bool = False, nd=Depends(nguoi_dung_hien_tai)):
    return (db.canh_bao_chua_xem(nd["id"]) if chi_chua_xem
            else db.tat_ca_canh_bao(nd["id"]))


@router.post("/canh-bao/{canh_bao_id}/da-xem")
def danh_dau_xem(canh_bao_id: int, nd=Depends(nguoi_dung_hien_tai)):
    db.danh_dau_da_xem(canh_bao_id, nd["id"])
    return {"ok": True}


@router.post("/canh-bao/da-xem-het")
def danh_dau_het(nd=Depends(nguoi_dung_hien_tai)):
    db.danh_dau_tat_ca_da_xem(nd["id"])
    return {"ok": True}


# ---------------------------------------------------------------------------
# BAO CAO
# ---------------------------------------------------------------------------

@router.get("/bao-cao")
def xuat_bao_cao(khu_vuc_id: int | None = None,
                 nd=Depends(nguoi_dung_hien_tai)):
    """
    Xuất lịch sử đo ra CSV, mở được bằng Excel.
    Mở trên trình duyệt thì thêm ?token=... vào địa chỉ (app tự ghép).
    """
    ds = db.lay_lich_su(nd["id"], khu_vuc_id, gioi_han=100000)

    buf = io.StringIO()
    buf.write("﻿")          # BOM de Excel doc dung tieng Viet
    w = csv.writer(buf)
    w.writerow(["Thời điểm", "Khu vực", "Loại cây", "Nguồn", "Người đo",
                "Số cây", "Diện tích (m2)", "Mật độ (cây/m2)",
                "Độ che phủ (%)", "Trạng thái", "Ghi chú"])

    for r in ds:
        w.writerow([
            r["thoi_diem"].replace("T", " "),
            r["ten_khu_vuc"] or "Không thuộc khu vực",
            r["ten_loai_rau"] or r["loai_rau"],
            TEN_NGUON.get(r["nguon"], r["nguon"]),
            r["nguoi_do"] or "",
            r["so_cay"], r["dien_tich"] or "", "" if r["mat_do"] is None else r["mat_do"],
            r["do_che_phu"] if r["do_che_phu"] is not None else "",
            TEN_TRANG_THAI.get(r["trang_thai"], r["trang_thai"]),
            r["ghi_chu"] or "",
        ])

    ten_tep = f"bao_cao_{datetime.now():%Y%m%d_%H%M}.csv"
    return StreamingResponse(
        io.BytesIO(buf.getvalue().encode("utf-8")),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{ten_tep}"'},
    )


@router.get("/bao-cao-tom-tat")
def bao_cao_tom_tat(khu_vuc_id: int | None = None,
                    nd=Depends(nguoi_dung_hien_tai)):
    """Báo cáo dạng văn bản, hiển thị ngay trong ứng dụng."""
    ds = db.lay_lich_su(nd["id"], khu_vuc_id, gioi_han=100000)
    if not ds:
        return {"noi_dung": "Chưa có lần đo nào."}

    co_mat_do = [r["mat_do"] for r in ds if r["mat_do"] is not None]
    co_che_phu = [r["do_che_phu"] for r in ds if r["do_che_phu"] is not None]
    dem = {k: sum(1 for r in ds if r["trang_thai"] == k)
           for k in ("dat", "day", "thua")}

    dong = ["BÁO CÁO ĐO MẬT ĐỘ",
            f"Lập ngày {datetime.now():%d/%m/%Y %H:%M} · {nd['ho_ten']}"]
    if khu_vuc_id:
        dong.append(f"Khu vực: {ds[0]['ten_khu_vuc']}")
    dong += ["", f"Tổng số lần đo: {len(ds)}"]
    if co_mat_do:
        dong.append(f"Mật độ trung bình: {sum(co_mat_do) / len(co_mat_do):.1f} cây/m²")
        dong.append(f"Cao nhất: {max(co_mat_do):.1f} · Thấp nhất: {min(co_mat_do):.1f}")
    if co_che_phu:
        dong.append(f"Độ che phủ trung bình: {sum(co_che_phu) / len(co_che_phu):.0f}%")
    dong += ["",
             f"Số lần mật độ vừa: {dem['dat']}",
             f"Số lần trồng dày: {dem['day']}",
             f"Số lần trồng thưa: {dem['thua']}",
             "", "CHI TIẾT"]

    for r in ds[:40]:
        t = r["thoi_diem"].replace("T", " ")[:16]
        md_txt = f"{r['mat_do']:.0f} cây/m²" if r["mat_do"] is not None else "—"
        dong.append(f"{t} · {r['ten_khu_vuc'] or 'Không thuộc khu vực'} · "
                    f"{r['so_cay']} cây · {md_txt} · "
                    f"{TEN_TRANG_THAI.get(r['trang_thai'], '')}")
    if len(ds) > 40:
        dong.append(f"... và {len(ds) - 40} lần đo khác")

    return {"noi_dung": "\n".join(dong)}


# ---------------------------------------------------------------------------
# XUAT BAO CAO (PDF / CSV / ZIP ANH)
# ---------------------------------------------------------------------------

def _du_lieu_bao_cao(chu_id, khu_vuc_id, tu_ngay, den_ngay, noi_dung):
    kv = db.lay_khu_vuc(khu_vuc_id, chu_id) if khu_vuc_id else None
    if khu_vuc_id and kv is None:
        raise HTTPException(404, "Không tìm thấy khu vực")
    lr = db.lay_loai_rau(kv["loai_rau"]) if kv else None
    ds = db.lay_lich_su(chu_id, khu_vuc_id, 100000, tu_ngay or None,
                        den_ngay or None)
    nd = [x for x in (noi_dung or "").split(",") if x in bao_cao.NOI_DUNG]
    try:
        tu = date.fromisoformat(tu_ngay) if tu_ngay else None
        den = date.fromisoformat(den_ngay) if den_ngay else None
    except ValueError:
        raise HTTPException(400, "Ngày không hợp lệ, dùng dạng năm-tháng-ngày")
    if tu_ngay and den_ngay:
        khoang = f"Từ {tu:%d/%m/%Y} đến {den:%d/%m/%Y}"
    elif tu_ngay:
        khoang = f"Từ {tu:%d/%m/%Y} đến nay"
    else:
        khoang = "Toàn bộ thời gian"
    return kv, lr, ds, nd or list(bao_cao.NOI_DUNG), khoang


@router.get("/bao-cao/xem-truoc")
def xem_truoc_bao_cao(khu_vuc_id: int | None = None, tu_ngay: str | None = None,
                      den_ngay: str | None = None, noi_dung: str = "",
                      ng=Depends(nguoi_dung_hien_tai)):
    """Số liệu để app hiện thẻ xem trước trước khi tạo báo cáo."""
    kv, _lr, ds, nd, khoang = _du_lieu_bao_cao(ng["id"], khu_vuc_id, tu_ngay,
                                               den_ngay, noi_dung)
    tt = bao_cao.tom_tat(ds, kv)
    return {**tt, "khoang": khoang,
            "ten_khu_vuc": kv["ten"] if kv else "Toàn bộ khu vực",
            "so_trang": bao_cao.uoc_tinh_so_trang(ds, nd),
            "so_anh": sum(1 for r in ds if bao_cao._anh_cua(r))}


@router.get("/bao-cao/xuat")
def xuat_bao_cao_tep(dinh_dang: str = "pdf", khu_vuc_id: int | None = None,
                     tu_ngay: str | None = None, den_ngay: str | None = None,
                     noi_dung: str = "", nd=Depends(nguoi_dung_hien_tai)):
    """
    Tạo file báo cáo.
      dinh_dang: pdf | csv | zip
      noi_dung (PDF): danh sách cách nhau dấu phẩy, gồm
                      tom_tat, bieu_do, anh, ban_do, bang
    """
    try:
        kv, lr, ds, ds_nd, khoang = _du_lieu_bao_cao(nd["id"], khu_vuc_id,
                                                    tu_ngay, den_ngay, noi_dung)
    except ValueError:
        raise HTTPException(400, "Ngày không hợp lệ")
    # ten file chi dung chu khong dau: header HTTP khong chua duoc chu co dau
    ten = f"bao_cao_{db.tao_ma(kv['ten']) if kv else 'tat_ca'}_{datetime.now():%Y%m%d_%H%M}"

    if dinh_dang == "pdf":
        du_lieu = bao_cao.tao_pdf(ds, kv, lr, ds_nd, nd["ho_ten"], khoang)
        loai, duoi = "application/pdf", "pdf"
    elif dinh_dang == "csv":
        du_lieu, loai, duoi = bao_cao.tao_csv(ds), "text/csv", "csv"
    elif dinh_dang == "zip":
        du_lieu, loai, duoi = bao_cao.tao_zip(ds, ds_nd), "application/zip", "zip"
    else:
        raise HTTPException(400, "Định dạng phải là pdf, csv hoặc zip")

    return Response(du_lieu, media_type=loai, headers={
        "Content-Disposition": f'attachment; filename="{ten}.{duoi}"'})
