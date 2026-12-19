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
from xml.sax.saxutils import escape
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
TEN_NGUON = {"anh": "Ảnh", "video": "Video", "truc_tiep": "Quét trực tiếp"}
LOI_KHUYEN = {"dat": "Mật độ phù hợp, giữ nguyên cách chăm sóc.",
              "thua": "Còn nhiều chỗ trống, nên trồng dặm thêm cây.",
              "day": "Cây mọc sát nhau, nên tỉa bớt để cây đủ nắng và thoáng gió.",
              "chua_ro": "Chưa tính được mật độ vì lần đo không có diện tích."}
NOI_DUNG = ("tom_tat", "bieu_do", "anh", "ban_do", "bang")

# bang mau giong app
XANH_REU = colors.HexColor("#3F5E2A")
XANH_BO = colors.HexColor("#7FA651")
KEM = colors.HexColor("#F7F3EA")
DAT = colors.HexColor("#C4704F")
CHU_NHAT = colors.HexColor("#6E6A60")
VIEN = colors.HexColor("#E6E0D2")
MAU_HEX = {"dat": "#5E8C3A", "day": "#D63A2B", "thua": "#B58900", "chua_ro": "#6E6A60"}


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

def _ten_khu_vuc(r):
    if not r.get("ten_khu_vuc"):
        return "Không thuộc khu vực"
    return f"{r['ten_vuon']} · {r['ten_khu_vuc']}" if r.get("ten_vuon") else r["ten_khu_vuc"]


def _xu_huong(ds):
    """So lan do dau va lan do cuoi (co mat do), noi bang loi."""
    co = [r for r in reversed(ds) if r["mat_do"] is not None]
    if len(co) < 2:
        return ""
    dau, cuoi = co[0]["mat_do"], co[-1]["mat_do"]
    chenh = cuoi - dau
    if abs(chenh) < max(1, dau * 0.1):
        return "Mật độ gần như không đổi so với lần đo đầu tiên."
    return (f"Mật độ {'tăng' if chenh > 0 else 'giảm'} {_so(abs(chenh))} cây/m² "
            f"so với lần đo đầu tiên ({_so(dau)} → {_so(cuoi)}).")


def _bang_khu_vuc(ds, rong, PHU, O):
    """Moi khu vuc mot dong: lan do gan nhat va tinh trang (bao cao tat ca)."""
    gan_nhat = {}
    so_lan = {}
    for r in ds:                       # moi nhat truoc
        k = _ten_khu_vuc(r)
        so_lan[k] = so_lan.get(k, 0) + 1
        gan_nhat.setdefault(k, r)
    if len(gan_nhat) < 2:
        return None
    hang = [[Paragraph(h, _kieu("h2", "BVP-SB", 9, colors.white)) for h in
             ("Vườn · khu vực", "Loại cây", "Số lần đo", "Mật độ gần nhất", "Tình trạng")]]
    for k, r in gan_nhat.items():
        hang.append([Paragraph(escape(x), O) for x in (
            k, r["ten_loai_rau"] or "", str(so_lan[k]),
            f"{_so(r['mat_do'])} cây/m²" if r["mat_do"] is not None else "—",
            TEN_TRANG_THAI.get(r["trang_thai"], ""))])
    bang = Table(hang, colWidths=[rong * c for c in (0.34, 0.16, 0.14, 0.2, 0.16)],
                 repeatRows=1)
    kieu = [("BACKGROUND", (0, 0), (-1, 0), XANH_REU),
            ("LINEBELOW", (0, 1), (-1, -1), 0.4, VIEN),
            ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
            ("TOPPADDING", (0, 0), (-1, -1), 5), ("BOTTOMPADDING", (0, 0), (-1, -1), 5)]
    for i, r in enumerate(gan_nhat.values(), start=1):
        kieu.append(("TEXTCOLOR", (4, i), (4, i), colors.HexColor(MAU_HEX.get(r["trang_thai"], "#6E6A60"))))
    bang.setStyle(TableStyle(kieu))
    return bang


def tao_pdf(ds, khu_vuc, loai_rau, noi_dung, nguoi_lap, khoang):
    _dang_ky_font()
    buf = io.BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=A4, leftMargin=16 * mm, rightMargin=16 * mm,
                            topMargin=16 * mm, bottomMargin=16 * mm,
                            title="Báo cáo mật độ cây trồng", author=nguoi_lap)
    rong = A4[0] - 32 * mm
    TD = _kieu("td", "BVP-B", 19, XANH_REU, spaceAfter=4)
    MUC = _kieu("muc", "BVP-B", 13, XANH_REU, spaceBefore=14, spaceAfter=6)
    THAN = _kieu("than", "BVP", 10, colors.HexColor("#2B2A26"))
    PHU = _kieu("phu", "BVP", 9, CHU_NHAT)
    O = _kieu("o", "BVP", 8.5)

    if khu_vuc:
        ten_kv = (f"{khu_vuc['ten_vuon']} · {khu_vuc['ten']}"
                  if khu_vuc.get("ten_vuon") else khu_vuc["ten"])
    else:
        ten_kv = "Tất cả vườn và khu vực"
    tt = tom_tat(ds, khu_vuc)
    the = [Paragraph("Báo cáo theo dõi mật độ cây trồng", TD)]

    # --- thong tin chung ---
    thong_tin = [("Vườn / khu vực", ten_kv), ("Thời gian", khoang)]
    if loai_rau:
        thong_tin.append(("Loại cây", f"{loai_rau['ten']} — mật độ phù hợp "
                          f"{_so(loai_rau['mat_do_min'], 0)}–{_so(loai_rau['mat_do_max'], 0)} cây/m²"))
    thong_tin.append(("Người lập", f"{nguoi_lap} · {datetime.now():%d/%m/%Y %H:%M}"))
    bang = Table([[Paragraph(a, PHU), Paragraph(escape(b), THAN)] for a, b in thong_tin],
                 colWidths=[rong * 0.24, rong * 0.76])
    bang.setStyle(TableStyle([("VALIGN", (0, 0), (-1, -1), "TOP"),
                              ("TOPPADDING", (0, 0), (-1, -1), 2),
                              ("BOTTOMPADDING", (0, 0), (-1, -1), 2),
                              ("LEFTPADDING", (0, 0), (-1, -1), 0)]))
    the += [bang, Spacer(1, 8)]

    if not ds:
        the.append(Paragraph("Không có lần đo nào trong khoảng thời gian đã chọn.", THAN))
        doc.build(the)
        return buf.getvalue()

    # --- ket luan nhanh: doc mot doan la biet vuon dang the nao ---
    ttc = tt["trang_thai_cuoi"]
    cuoi = ds[0]
    md_cuoi = (f"{_so(tt['mat_do_cuoi'])} cây/m²" if tt["mat_do_cuoi"] is not None
               else "chưa có mật độ")
    noi = (f"<b>Lần đo gần nhất</b> ({_ngay(tt['den']):%d/%m/%Y}, {escape(_ten_khu_vuc(cuoi))}): "
           f"đếm được <b>{tt['so_cay_cuoi']} cây</b>, mật độ <b>{md_cuoi}</b> — "
           f"<b>{TEN_TRANG_THAI.get(ttc, '')}</b>. {LOI_KHUYEN.get(ttc, '')}")
    xu = _xu_huong(ds) if khu_vuc else ""
    ket = [Paragraph(noi, THAN)]
    if xu:
        ket.append(Spacer(1, 4))
        ket.append(Paragraph(xu, THAN))
    hop = Table([[ket]], colWidths=[rong])
    hop.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#EEF3E6")),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.HexColor(MAU_HEX.get(ttc, "#6E6A60"))),
        ("LEFTPADDING", (0, 0), (-1, -1), 10), ("RIGHTPADDING", (0, 0), (-1, -1), 10),
        ("TOPPADDING", (0, 0), (-1, -1), 8), ("BOTTOMPADDING", (0, 0), (-1, -1), 8)]))
    the += [Paragraph("Kết luận nhanh", MUC), hop]

    # --- tom tat ---
    if "tom_tat" in noi_dung:
        the.append(Paragraph("Số liệu tổng hợp", MUC))
        o = [
            ("Số lần đo", f"{tt['so_lan']}"),
            ("Mật độ trung bình", f"{_so(tt['mat_do_tb'])} cây/m²"),
            ("Cao nhất · thấp nhất", f"{_so(tt['mat_do_cao'])} · {_so(tt['mat_do_thap'])}"),
            ("Độ che phủ trung bình", f"{_so(tt['che_phu_tb'], 0)}%"),
        ]
        SO = _kieu("so", "BVP-B", 14, XANH_REU)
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
        the += [bang, Spacer(1, 6)]
        d = tt["dem"]
        khoang_ngay = ""
        if tt.get("ngay_tu") is not None:
            khoang_ngay = f" (cây được {tt['ngay_tu']} đến {tt['ngay_den']} ngày tuổi)"
        the.append(Paragraph(
            f"Đo từ {_ngay(tt['tu']):%d/%m/%Y} đến {_ngay(tt['den']):%d/%m/%Y}{khoang_ngay}. "
            f"Trong {tt['so_lan']} lần đo có {d['dat']} lần mật độ phù hợp, "
            f"{d['day']} lần trồng quá dày và {d['thua']} lần trồng quá thưa.", THAN))
        if not khu_vuc:
            bkv = _bang_khu_vuc(ds, rong, PHU, O)
            if bkv is not None:
                the += [Paragraph("Tình trạng từng khu vực", MUC), bkv]

    # --- bieu do ---
    if "bieu_do" in noi_dung:
        png = _ve_bieu_do(ds, khu_vuc, loai_rau)
        if png:
            the.append(KeepTogether([
                Paragraph("Mật độ theo thời gian", MUC),
                Image(png, width=rong, height=rong * 3.0 / 7.2),
                Paragraph("Dải xanh nhạt là khoảng mật độ phù hợp. Chấm xanh: phù hợp, "
                          "chấm vàng: quá thưa, chấm nâu: quá dày.", PHU)]))

    # --- anh co mask ---
    def luoi_anh(tieu_de, giai_thich, cap):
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
            o.append([Image(nho, width=ch * w / h, height=ch), Paragraph(escape(chu), PHU)])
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
        the.append(KeepTogether([Paragraph(tieu_de, MUC), Paragraph(giai_thich, PHU),
                                 Spacer(1, 4), bang]))

    def chu_thich(r):
        t = _ngay(r["thoi_diem"])
        md = f" · {_so(r['mat_do'])} cây/m²" if r["mat_do"] is not None else ""
        gc = f" · {r['ghi_chu']}" if r.get("ghi_chu") else ""
        kv = "" if khu_vuc else f"{_ten_khu_vuc(r)} · "
        return f"{kv}{t:%d/%m %H:%M} · {r['so_cay']} cây{md}{gc}"

    if "anh" in noi_dung:
        luoi_anh("Ảnh đếm cây",
                 "Mỗi cây được viền đỏ và đánh số thứ tự, số lớn nhất là tổng số cây.",
                 [(_anh_cua(r), chu_thich(r)) for r in ds if _anh_cua(r)][:6])
    if "ban_do" in noi_dung:
        luoi_anh("Bản đồ mật độ",
                 "Vàng: chỗ trồng thưa, nên dặm thêm · Xanh: mật độ vừa · "
                 "Đỏ: chỗ trồng dày, nên tỉa bớt.",
                 [(r["anh_ban_do"], chu_thich(r)) for r in ds if r.get("anh_ban_do")][:4])

    # --- bang chi tiet ---
    if "bang" in noi_dung:
        the.append(PageBreak() if len(the) > 14 else Spacer(1, 4))
        the.append(Paragraph("Chi tiết từng lần đo", MUC))
        dau = ["Thời điểm", "Vườn · khu vực", "Ghi chú", "Cách đo", "Số cây",
               "Cây/m²", "Che phủ", "Tình trạng"]
        hang = [[Paragraph(h, _kieu("h", "BVP-SB", 8.5, colors.white)) for h in dau]]
        for r in ds:
            hang.append([Paragraph(escape(x), O) for x in (
                f"{_ngay(r['thoi_diem']):%d/%m/%Y %H:%M}",
                _ten_khu_vuc(r), r.get("ghi_chu") or "",
                TEN_NGUON.get(r["nguon"], ""), str(r["so_cay"]), _so(r["mat_do"]),
                f"{_so(r['do_che_phu'], 0)}%" if r["do_che_phu"] is not None else "—",
                TEN_TRANG_THAI.get(r["trang_thai"], ""))])
        rong_cot = [22, 27, 22, 16, 12, 15, 14, 18]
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

    # --- cach doc ---
    the.append(KeepTogether([
        Paragraph("Cách đọc báo cáo", MUC),
        Paragraph("<b>Mật độ</b>: số cây trên mỗi mét vuông, tính từ số cây đếm được và "
                  "diện tích vùng chụp (ước tính theo chiều cao người chụp hoặc nhập tay).", THAN),
        Paragraph("<b>Độ che phủ</b>: phần trăm mặt đất được lá che, tăng dần khi cây lớn.", THAN),
        Paragraph("<b>Tình trạng</b>: so mật độ với khoảng phù hợp của loại cây. Dưới khoảng "
                  "là quá thưa, trên khoảng là quá dày.", THAN),
        Paragraph("Số liệu do ứng dụng tự đếm bằng AI, có thể lệch khoảng 1–2 cây mỗi ảnh "
                  "với cây sát mép ảnh hoặc lá chồng lên nhau.", PHU)]))

    def chan_trang(canvas, _doc):
        canvas.saveState()
        canvas.setFont("BVP", 8)
        canvas.setFillColor(CHU_NHAT)
        canvas.drawString(16 * mm, 9 * mm, "Đếm thân, lá · Báo cáo mật độ cây trồng")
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
    w.writerow(["Thời điểm", "Vườn", "Khu vực", "Loại cây", "Cách đo", "Người đo",
                "Số cây", "Diện tích (m2)", "Mật độ (cây/m2)",
                "Độ che phủ (%)", "Trạng thái", "Ghi chú"])
    for r in ds:
        w.writerow([
            r["thoi_diem"].replace("T", " "),
            r.get("ten_vuon") or "",
            r["ten_khu_vuc"] or "Không thuộc khu vực",
            r["ten_loai_rau"] or r["loai_rau"],
            TEN_NGUON.get(r["nguon"], r["nguon"]),
            r["nguoi_do"] or "",
            r["so_cay"], r["dien_tich"] or "", "" if r["mat_do"] is None else r["mat_do"],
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
