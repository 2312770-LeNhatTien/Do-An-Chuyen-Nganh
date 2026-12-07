"""
Xuat bao cao: PDF, CSV, ZIP anh.

App chon khu vuc, khoang thoi gian va noi dung can dua vao; may chu tao
file roi tra ve de app chia se (Zalo, Gmail, Drive...).

PDF dung reportlab, bieu do ve bang matplotlib. Phong chu Be Vietnam Pro
di kem trong thu muc fonts/ nen chu tieng Viet hien dung tren moi may.
"""
import csv
import io
import zipfile
from datetime import date, datetime
from pathlib import Path

import matplotlib
matplotlib.use("Agg")                     # ve khong can man hinh
import matplotlib.pyplot as plt           # noqa: E402
from matplotlib import font_manager       # noqa: E402
from reportlab.lib import colors          # noqa: E402
from reportlab.lib.pagesizes import A4    # noqa: E402
from reportlab.lib.styles import ParagraphStyle   # noqa: E402
from reportlab.lib.units import mm        # noqa: E402
from reportlab.pdfbase import pdfmetrics  # noqa: E402
from reportlab.pdfbase.ttfonts import TTFont      # noqa: E402
from reportlab.platypus import (Image, KeepTogether, PageBreak, Paragraph,  # noqa: E402
                                SimpleDocTemplate, Spacer, Table, TableStyle)

from PIL import Image as PI               # noqa: E402

import luu_tep                             # noqa: E402

THU_MUC_FONT = Path(__file__).parent / "fonts"
TEN_TRANG_THAI = {"day": "Quá dày", "thua": "Quá thưa",
                  "dat": "Phù hợp", "chua_ro": "Chưa rõ"}
TEN_NGUON = {"anh": "Ảnh", "video": "Video", "truc_tiep": "Realtime"}
NOI_DUNG = ("tom_tat", "bieu_do", "anh", "ban_do", "bang")

# bang mau giong app
XANH_REU = colors.HexColor("#3F5E2A")
XANH_BO = colors.HexColor("#7FA651")
KEM = colors.HexColor("#F7F3EA")
DAT = colors.HexColor("#C4704F")
CHU_NHAT = colors.HexColor("#6E6A60")
VIEN = colors.HexColor("#E6E0D2")
MAU_HEX = {"dat": "#5E8C3A", "day": "#C4704F", "thua": "#D9A23B", "chua_ro": "#6E6A60"}


# ---------------------------------------------------------------------------
# PHONG CHU
# ---------------------------------------------------------------------------

_DA_DANG_KY = False


def _dang_ky_font():
    global _DA_DANG_KY
    if _DA_DANG_KY:
        return
    pdfmetrics.registerFont(TTFont("BVP", str(THU_MUC_FONT / "BeVietnamPro-Regular.ttf")))
    pdfmetrics.registerFont(TTFont("BVP-B", str(THU_MUC_FONT / "BeVietnamPro-Bold.ttf")))
    pdfmetrics.registerFont(TTFont("BVP-SB", str(THU_MUC_FONT / "BeVietnamPro-SemiBold.ttf")))
    for f in ("Regular", "Bold", "SemiBold"):
        font_manager.fontManager.addfont(str(THU_MUC_FONT / f"BeVietnamPro-{f}.ttf"))
    plt.rcParams["font.family"] = "Be Vietnam Pro"
    _DA_DANG_KY = True


def _kieu(ten, font="BVP", co=10, mau=colors.black, **k):
    return ParagraphStyle(ten, fontName=font, fontSize=co, leading=co * 1.4,
                          textColor=mau, **k)


# ---------------------------------------------------------------------------
# TIEN ICH
# ---------------------------------------------------------------------------

def _ngay(s):
    return datetime.fromisoformat(s)


def _so(v, le=1):
    """12.5 -> '12,5' (dau phay kieu Viet Nam)."""
    if v is None:
        return "—"
    return f"{v:.{le}f}".replace(".", ",")


def _ngay_sau_trong(khu_vuc, thoi_diem):
    if not khu_vuc or not khu_vuc.get("ngay_trong"):
        return None
    return (_ngay(thoi_diem).date() - date.fromisoformat(khu_vuc["ngay_trong"])).days


def tom_tat(ds, khu_vuc=None):
    """So lieu tom tat dung chung cho PDF va man hinh xem truoc."""
    if not ds:
        return {"so_lan": 0}
    cu_nhat, moi_nhat = ds[-1], ds[0]          # ds sap xep moi nhat truoc
    md = [r["mat_do"] for r in ds if r["mat_do"] is not None]
    cp = [r["do_che_phu"] for r in ds if r["do_che_phu"] is not None]
    return {
        "so_lan": len(ds),
        "tu": cu_nhat["thoi_diem"], "den": moi_nhat["thoi_diem"],
        "ngay_tu": _ngay_sau_trong(khu_vuc, cu_nhat["thoi_diem"]),
        "ngay_den": _ngay_sau_trong(khu_vuc, moi_nhat["thoi_diem"]),
        "mat_do_tb": sum(md) / len(md) if md else None,
        "mat_do_cao": max(md) if md else None,
        "mat_do_thap": min(md) if md else None,
        "che_phu_tb": sum(cp) / len(cp) if cp else None,
        "mat_do_cuoi": moi_nhat["mat_do"],
        "so_cay_cuoi": moi_nhat["so_cay"],
        "trang_thai_cuoi": moi_nhat["trang_thai"],
        "dem": {k: sum(1 for r in ds if r["trang_thai"] == k)
                for k in ("dat", "day", "thua")},
    }


def _anh_cua(r):
    """Anh co mask cua mot lan do: anh ket qua, hoac khung video dau tien."""
    if r.get("anh_ket_qua"):
        return r["anh_ket_qua"]
    k = r.get("khung_tieu_bieu") or []
    return k[0] if k else None


def _tep(duong_dan):
    p = luu_tep._tep_that(duong_dan) if duong_dan else None
    return p if p is not None and p.exists() else None


def uoc_tinh_so_trang(ds, noi_dung):
    trang = 1
    if "bieu_do" in noi_dung:
        trang += 0.5
    if "anh" in noi_dung:
        trang += min(6, sum(1 for r in ds if _anh_cua(r))) / 4
    if "ban_do" in noi_dung:
        trang += min(4, sum(1 for r in ds if r.get("anh_ban_do"))) / 4
    if "bang" in noi_dung:
        trang += len(ds) / 30
    return max(1, round(trang))


# ---------------------------------------------------------------------------
# BIEU DO
# ---------------------------------------------------------------------------

def _ve_bieu_do(ds, khu_vuc, loai_rau):
    """Bieu do vung mat do theo thoi gian, co dai nguong phu hop. Tra ve PNG."""
    diem = [r for r in reversed(ds) if r["mat_do"] is not None]
    if len(diem) < 2:
        return None
    nst = [_ngay_sau_trong(khu_vuc, r["thoi_diem"]) for r in diem]
    if all(v is not None for v in nst) and len(set(nst)) >= 2:
        # nhieu lan do trong cung mot ngay thi lay trung binh ngay do
        theo_ngay = {}
        for n, r in zip(nst, diem):
            theo_ngay.setdefault(n, []).append(r)
        x = sorted(theo_ngay)
        y = [sum(r["mat_do"] for r in theo_ngay[n]) / len(theo_ngay[n]) for n in x]
        tt = [theo_ngay[n][-1]["trang_thai"] for n in x]
        nhan_x = "Ngày sau trồng"
    else:
        x = list(range(1, len(diem) + 1))
        y = [r["mat_do"] for r in diem]
        tt = [r["trang_thai"] for r in diem]
        nhan_x = "Lần đo"

    fig, ax = plt.subplots(figsize=(7.2, 3.0), dpi=200)
    if loai_rau:
        ax.axhspan(loai_rau["mat_do_min"], loai_rau["mat_do_max"],
                   color="#7FA651", alpha=0.16, lw=0, label="Vùng phù hợp")
    ax.fill_between(x, y, min(y + [loai_rau["mat_do_min"] if loai_rau else min(y)]) * 0.85,
                    color="#5E8C3A", alpha=0.18, lw=0)
    ax.plot(x, y, color="#3F5E2A", lw=2.2)
    for xi, yi, t in zip(x, y, tt):
        ax.scatter([xi], [yi], s=34, zorder=3, edgecolor="white", linewidth=1.4,
                   color=MAU_HEX.get(t, "#6E6A60"))
    if nhan_x == "Lần đo":
        ax.set_xticks(x)
    ax.set_xlabel(nhan_x, color="#6E6A60", fontsize=9)
    ax.set_ylabel("cây/m²", color="#6E6A60", fontsize=9)
    ax.tick_params(colors="#6E6A60", labelsize=8)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    for s in ("left", "bottom"):
        ax.spines[s].set_color("#D8D2C4")
    ax.grid(axis="y", color="#ECE7DC", lw=0.8)
    if loai_rau:
        ax.legend(loc="upper right", frameon=False, fontsize=8)
    fig.tight_layout()
    buf = io.BytesIO()
    fig.savefig(buf, format="png")
    plt.close(fig)
    buf.seek(0)
    return buf


# ---------------------------------------------------------------------------
# PDF
# ---------------------------------------------------------------------------

def tao_pdf(ds, khu_vuc, loai_rau, noi_dung, nguoi_lap, khoang):
    _dang_ky_font()
    buf = io.BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=A4, leftMargin=16 * mm, rightMargin=16 * mm,
                            topMargin=16 * mm, bottomMargin=16 * mm,
                            title="Báo cáo mật độ", author=nguoi_lap)
    rong = A4[0] - 32 * mm
    TD = _kieu("td", "BVP-B", 20, XANH_REU, spaceAfter=2)
    MUC = _kieu("muc", "BVP-B", 13, XANH_REU, spaceBefore=12, spaceAfter=6)
    THAN = _kieu("than", "BVP", 10, colors.HexColor("#2B2A26"))
    PHU = _kieu("phu", "BVP", 9, CHU_NHAT)

    ten_kv = khu_vuc["ten"] if khu_vuc else "Toàn bộ khu vực"
    tt = tom_tat(ds, khu_vuc)
    the = []

    # --- tieu de ---
    the.append(Paragraph(f"Báo cáo mật độ — {ten_kv}", TD))
    dong_phu = [f"Lập ngày {datetime.now():%d/%m/%Y %H:%M} · {nguoi_lap}", khoang]
    if loai_rau:
        dong_phu.append(f"{loai_rau['ten']} · mật độ phù hợp "
                        f"{_so(loai_rau['mat_do_min'], 0)}–{_so(loai_rau['mat_do_max'], 0)} cây/m²")
    the.append(Paragraph(" · ".join(d for d in dong_phu if d), PHU))
    the.append(Spacer(1, 8))

    if not ds:
        the.append(Paragraph("Không có lần quét nào trong khoảng thời gian đã chọn.", THAN))
        doc.build(the)
        return buf.getvalue()

    # --- tom tat ---
    if "tom_tat" in noi_dung:
        the.append(Paragraph("Tóm tắt số liệu", MUC))
        o = [
            ("Số lần quét", f"{tt['so_lan']}"),
            ("Mật độ gần nhất", f"{_so(tt['mat_do_cuoi'])} cây/m²"),
            ("Mật độ trung bình", f"{_so(tt['mat_do_tb'])} cây/m²"),
            ("Độ phủ trung bình", f"{_so(tt['che_phu_tb'], 0)}%"),
        ]
        SO = _kieu("so", "BVP-B", 15, XANH_REU)
        bang = Table([[Paragraph(n, PHU) for n, _ in o],
                      [Paragraph(v, SO) for _, v in o]],
                     colWidths=[rong / 4] * 4)
        bang.setStyle(TableStyle([
            ("BACKGROUND", (0, 0), (-1, -1), KEM),
            ("BOX", (0, 0), (-1, -1), 0.6, VIEN),
            ("INNERGRID", (0, 0), (-1, -1), 0.6, colors.white),
            ("TOPPADDING", (0, 0), (-1, -1), 6), ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ("LEFTPADDING", (0, 0), (-1, -1), 8),
        ]))
        the.append(bang)
        the.append(Spacer(1, 6))
        khoang_ngay = ""
        if tt.get("ngay_tu") is not None:
            khoang_ngay = f" (ngày {tt['ngay_tu']} đến ngày {tt['ngay_den']} sau trồng)"
        the.append(Paragraph(
            f"Từ {_ngay(tt['tu']):%d/%m/%Y} đến {_ngay(tt['den']):%d/%m/%Y}{khoang_ngay}. "
            f"Mật độ cao nhất {_so(tt['mat_do_cao'])}, thấp nhất {_so(tt['mat_do_thap'])} cây/m². "
            f"Số lần phù hợp: {tt['dem']['dat']} · quá dày: {tt['dem']['day']} · "
            f"quá thưa: {tt['dem']['thua']}. Lần quét gần nhất: "
            f"{TEN_TRANG_THAI.get(tt['trang_thai_cuoi'], '')}.", THAN))

    # --- bieu do ---
    if "bieu_do" in noi_dung:
        png = _ve_bieu_do(ds, khu_vuc, loai_rau)
        if png:
            the.append(Paragraph("Mật độ theo thời gian", MUC))
            the.append(Image(png, width=rong, height=rong * 3.0 / 7.2))

    # --- anh co mask ---
    def luoi_anh(tieu_de, cap):
        o = []
        for duong, chu in cap:
            p = _tep(duong)
            if p is None:
                continue
            anh = PI.open(p).convert("RGB")
            w, h = anh.size
            anh.thumbnail((1000, 1000))            # thu nho cho file PDF nhe hon
            nho = io.BytesIO()
            anh.save(nho, "JPEG", quality=82)
            nho.seek(0)
            cw = rong / 2 - 6
            ch = min(cw * h / w, 92 * mm)
            o.append([Image(nho, width=ch * w / h, height=ch), Paragraph(chu, PHU)])
        if not o:
            return
        hang = []
        for i in range(0, len(o), 2):
            cap2 = o[i:i + 2] + ([["", ""]] if len(o[i:i + 2]) == 1 else [])
            hang.append([cap2[0][0], cap2[1][0]])
            hang.append([cap2[0][1], cap2[1][1]])
        bang = Table(hang, colWidths=[rong / 2] * 2)
        bang.setStyle(TableStyle([("ALIGN", (0, 0), (-1, -1), "CENTER"),
                                  ("VALIGN", (0, 0), (-1, -1), "TOP"),
                                  ("BOTTOMPADDING", (0, 0), (-1, -1), 6)]))
        the.append(KeepTogether([Paragraph(tieu_de, MUC), bang]))

    def chu_thich(r):
        t = _ngay(r["thoi_diem"])
        nst = _ngay_sau_trong(khu_vuc, r["thoi_diem"])
        md = f" · {_so(r['mat_do'])} cây/m²" if r["mat_do"] is not None else ""
        return (f"{t:%d/%m %H:%M}{f' · ngày {nst}' if nst is not None else ''} · "
                f"{TEN_NGUON.get(r['nguon'], '')} · {r['so_cay']} cây{md}")

    if "anh" in noi_dung:
        luoi_anh("Ảnh có mask và số đếm",
                 [(_anh_cua(r), chu_thich(r)) for r in ds if _anh_cua(r)][:6])
    if "ban_do" in noi_dung:
        luoi_anh("Bản đồ mật độ phân bố",
                 [(r["anh_ban_do"], chu_thich(r)) for r in ds if r.get("anh_ban_do")][:4])

    # --- bang chi tiet ---
    if "bang" in noi_dung:
        the.append(PageBreak() if len(the) > 12 else Spacer(1, 4))
        the.append(Paragraph("Bảng chi tiết từng lần quét", MUC))
        o = _kieu("o", "BVP", 8.5)
        dau = ["Thời điểm", "Khu vực", "Nguồn", "Người đo", "Số cây",
               "Cây/m²", "Độ phủ", "Trạng thái"]
        hang = [[Paragraph(h, _kieu("h", "BVP-SB", 8.5, colors.white)) for h in dau]]
        for r in ds:
            hang.append([Paragraph(x, o) for x in (
                f"{_ngay(r['thoi_diem']):%d/%m/%Y %H:%M}",
                r["ten_khu_vuc"] or "—", TEN_NGUON.get(r["nguon"], ""),
                r["nguoi_do"] or "—", str(r["so_cay"]), _so(r["mat_do"]),
                f"{_so(r['do_che_phu'], 0)}%" if r["do_che_phu"] is not None else "—",
                TEN_TRANG_THAI.get(r["trang_thai"], ""))])
        rong_cot = [27, 26, 17, 26, 13, 15, 14, 20]
        tong = sum(rong_cot)
        bang = Table(hang, colWidths=[rong * c / tong for c in rong_cot], repeatRows=1)
        kieu = [("BACKGROUND", (0, 0), (-1, 0), XANH_REU),
                ("LINEBELOW", (0, 1), (-1, -1), 0.4, VIEN),
                ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                ("TOPPADDING", (0, 0), (-1, -1), 4), ("BOTTOMPADDING", (0, 0), (-1, -1), 4)]
        for i in range(1, len(hang)):
            if i % 2 == 0:
                kieu.append(("BACKGROUND", (0, i), (-1, i), KEM))
        bang.setStyle(TableStyle(kieu))
        the.append(bang)

    def chan_trang(canvas, _doc):
        canvas.saveState()
        canvas.setFont("BVP", 8)
        canvas.setFillColor(CHU_NHAT)
        canvas.drawString(16 * mm, 9 * mm, "Đếm thân, lá · Báo cáo mật độ")
        canvas.drawRightString(A4[0] - 16 * mm, 9 * mm, f"Trang {canvas.getPageNumber()}")
        canvas.restoreState()

    doc.build(the, onFirstPage=chan_trang, onLaterPages=chan_trang)
    return buf.getvalue()


# ---------------------------------------------------------------------------
# CSV VA ZIP
# ---------------------------------------------------------------------------

def tao_csv(ds):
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
            r["so_cay"], r["dien_tich"] or "", r["mat_do"] or "",
            r["do_che_phu"] if r["do_che_phu"] is not None else "",
            TEN_TRANG_THAI.get(r["trang_thai"], r["trang_thai"]),
            r["ghi_chu"] or "",
        ])
    return buf.getvalue().encode("utf-8")


def tao_zip(ds, noi_dung):
    """Anh ket qua (+ ban do) cua tung lan quet, kem bang CSV."""
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("chi_tiet.csv", tao_csv(ds))
        for r in ds:
            ten = (f"{_ngay(r['thoi_diem']):%Y%m%d_%H%M}_"
                   f"{(r['ten_khu_vuc'] or 'khong_khu_vuc').replace(' ', '_')}_{r['id']}")
            cac_tep = []
            if r.get("anh_ket_qua"):
                cac_tep.append((r["anh_ket_qua"], "mask"))
            for i, k in enumerate(r.get("khung_tieu_bieu") or []):
                cac_tep.append((k, f"khung{i + 1}"))
            if "ban_do" in noi_dung and r.get("anh_ban_do"):
                cac_tep.append((r["anh_ban_do"], "ban_do"))
            for duong, hau_to in cac_tep:
                p = _tep(duong)
                if p is not None:
                    z.write(p, f"{ten}_{hau_to}{p.suffix}")
    return buf.getvalue()
