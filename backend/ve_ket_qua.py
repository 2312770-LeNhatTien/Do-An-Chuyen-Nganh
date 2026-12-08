"""
Ve ket qua len anh: vien do tung cay, so ID, ban do mat do, bang so.

MASK: chi ve VIEN DO quanh tung cay, khong to mau ben trong de van nhin ro
la that. Moi cay co cham tam va o so ID mau do.

Chu tieng Viet co dau: OpenCV khong ve duoc nen dung thu vien PIL voi phong
chu co san tren may (Arial tren Windows, DejaVu tren Linux). Khong tim thay
phong chu nao thi ve chu khong dau bang OpenCV.
"""
import unicodedata
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Dinh dang BGR cho OpenCV
DO = (60, 60, 255)
TRANG = (255, 255, 255)

# mau ban do mat do (BGR) - mau diu, phu mong len anh de van thay ro cay
MAU_TRANG_THAI = {
    "thua": (70, 205, 250),     # vang
    "dat": (110, 205, 110),     # xanh la
    "day": (100, 100, 235),     # do
}
TEN_VUNG = {"thua": "Thưa", "dat": "Vừa", "day": "Dày"}
TEN_MAU = {"thua": "Vàng", "dat": "Xanh", "day": "Đỏ"}


PHONG_CHU = [
    str(Path(__file__).parent / "fonts" / "BeVietnamPro-Bold.ttf"),   # di kem do an
    "C:/Windows/Fonts/arialbd.ttf",
    "C:/Windows/Fonts/segoeuib.ttf",
    "C:/Windows/Fonts/tahomabd.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/Library/Fonts/Arial Bold.ttf",
]


# ---------------------------------------------------------------------------
# CHU TIENG VIET
# ---------------------------------------------------------------------------

@lru_cache(maxsize=16)
def _phong_chu(co: int):
    for p in PHONG_CHU:
        if Path(p).exists():
            return ImageFont.truetype(p, co)
    return None


def _bo_dau(s: str) -> str:
    s = s.replace("đ", "d").replace("Đ", "D")
    return "".join(c for c in unicodedata.normalize("NFD", s)
                   if unicodedata.category(c) != "Mn")


def ve_bang(anh, dong, goc=(16, 16), le=16, do_mo=0.72):
    """
    Ve bang chu nen toi o goc anh.
    dong: danh sach (noi_dung, co_chu, mau_RGB)
    """
    h, w = anh.shape[:2]
    font = [_phong_chu(int(co)) for _, co, _ in dong]

    kich_thuoc = []
    for (s, co, _), f in zip(dong, font):
        if f is not None:
            x0, y0, x1, y1 = f.getbbox(s)
            kich_thuoc.append((x1, int(co * 1.25)))
        else:
            (tw, th), _ = cv2.getTextSize(_bo_dau(s), cv2.FONT_HERSHEY_SIMPLEX,
                                          co / 30, 2)
            kich_thuoc.append((tw, int(co * 1.25)))

    x0, y0 = goc
    x1 = min(w, x0 + max(k[0] for k in kich_thuoc) + 2 * le)
    y1 = min(h, y0 + sum(k[1] for k in kich_thuoc) + 2 * le)
    if x1 <= x0 or y1 <= y0:
        return anh

    vung = anh[y0:y1, x0:x1]
    anh[y0:y1, x0:x1] = (vung * (1 - do_mo)).astype(np.uint8)

    if all(f is not None for f in font):
        pil = Image.fromarray(cv2.cvtColor(anh[y0:y1, x0:x1], cv2.COLOR_BGR2RGB))
        ve = ImageDraw.Draw(pil)
        y = le
        for (s, co, mau), f, (_, cao) in zip(dong, font, kich_thuoc):
            ve.text((le, y), s, font=f, fill=mau)
            y += cao
        anh[y0:y1, x0:x1] = cv2.cvtColor(np.asarray(pil), cv2.COLOR_RGB2BGR)
    else:
        y = y0 + le
        for (s, co, mau), (_, cao) in zip(dong, kich_thuoc):
            cv2.putText(anh, _bo_dau(s), (x0 + le, y + int(co * 0.9)),
                        cv2.FONT_HERSHEY_SIMPLEX, co / 30, mau[::-1], 2)
            y += cao
    return anh


# ---------------------------------------------------------------------------
# MASK VA SO ID
# ---------------------------------------------------------------------------

def _ti_le(anh):
    """Do lon net ve, chu theo kich thuoc anh (anh 720 diem rong = 1)."""
    return max(0.6, max(anh.shape[:2]) / 960)


def ve_nhan_id(anh, so, x, y, s):
    """O so mau do, chu trang, dat o goc tren ben trai cua cay."""
    nhan = str(so)
    co, day = 0.8 * s, max(2, round(2 * s))
    (tw, th), _ = cv2.getTextSize(nhan, cv2.FONT_HERSHEY_SIMPLEX, co, day)
    pad = round(6 * s)
    x = int(max(0, min(anh.shape[1] - tw - 2 * pad, x)))
    y = int(max(th + 2 * pad, y))
    cv2.rectangle(anh, (x, y - th - 2 * pad), (x + tw + 2 * pad, y), DO, -1)
    cv2.putText(anh, nhan, (x + pad, y - pad), cv2.FONT_HERSHEY_SIMPLEX, co,
                TRANG, day, cv2.LINE_AA)


def ve_cay(anh, items):
    """
    Ve tung cay: vien do quanh mask, cham tam, o so ID.
    items: danh sach dict {"so", "poly", "tam", "box"}; so = None thi khong
    ghi so (cay chua duoc dem).
    """
    s = _ti_le(anh)
    ra = anh.copy()
    day = max(2, round(3 * s))
    for it in items:
        if it.get("poly") is not None and len(it["poly"]) >= 3:
            cv2.polylines(ra, [np.asarray(it["poly"], np.int32)], True, DO, day,
                          cv2.LINE_AA)
    for it in items:
        cx, cy = map(int, it["tam"])
        r = max(5, round(7 * s))
        cv2.circle(ra, (cx, cy), r, DO, -1)
        cv2.circle(ra, (cx, cy), r, TRANG, max(1, round(2 * s)))
        if it.get("so") is not None:
            ve_nhan_id(ra, it["so"], it["box"][0], it["box"][1], s)
    return ra


def ve_anh_ket_qua(anh, items, so_cay, do_che_phu=None):
    """Anh ket qua dem: mask + ID tung cay, bang tong o goc."""
    ra = ve_cay(anh, items)
    s = _ti_le(anh)
    dong = [(f"Tổng: {so_cay} cây", 34 * s, (120, 255, 120))]
    if do_che_phu is not None:
        dong.append((f"Độ che phủ: {do_che_phu:.0f}%", 20 * s, (255, 255, 255)))
    return ve_bang(ra, dong, goc=(round(16 * s), round(16 * s)), le=round(14 * s))


# ---------------------------------------------------------------------------
# BAN DO MAT DO
# ---------------------------------------------------------------------------

def ve_ban_do(anh, ban_do, loai_rau, items, do_mo=0.38):
    """
    To mau tung cho theo mat do: vang = thua, xanh = vua, do = day.
    Mau phu mong, ranh gioi la duong trang manh, chu thich gon o goc anh.
    """
    h, w = anh.shape[:2]
    s = _ti_le(anh)
    md = cv2.resize(ban_do["mat_do"], (w, h), interpolation=cv2.INTER_LINEAR)

    nhan = np.zeros((h, w), np.uint8)
    nhan[md < loai_rau["mat_do_min"]] = 1
    nhan[md > loai_rau["mat_do_max"]] = 2
    lop = np.empty_like(anh)
    for i, k in enumerate(("dat", "thua", "day")):
        lop[nhan == i] = MAU_TRANG_THAI[k]
    ra = cv2.addWeighted(lop, do_mo, anh, 1 - do_mo, 0)

    # duong ranh gioi giua cac vung, mong va trang
    vien = cv2.morphologyEx(nhan, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8))
    ra[vien > 0] = (ra[vien > 0] * 0.3 + 255 * 0.7).astype(np.uint8)

    for it in items:
        cx, cy = map(int, it["tam"])
        r = max(4, round(5 * s))
        cv2.circle(ra, (cx, cy), r, TRANG, -1)
        cv2.circle(ra, (cx, cy), r, (40, 40, 40), max(1, round(1.5 * s)))
    return _chu_thich_ban_do(ra, ban_do["ti_le"], s)


def _chu_thich_ban_do(anh, ti_le, s):
    """Bang chu thich: o mau + 'Thua' + phan tram, nen toi mo o goc trai."""
    font = _phong_chu(round(20 * s))
    font_to = _phong_chu(round(22 * s))
    if font is None:
        return ve_bang(anh, [(f"{TEN_MAU[k]} - {TEN_VUNG[k]}: {ti_le[k]}%",
                              20 * s, (255, 255, 255)) for k in TEN_VUNG])
    le, dong, o = round(14 * s), round(32 * s), round(18 * s)
    chu = max(font.getlength(f"{TEN_MAU[k]} · {TEN_VUNG[k]}") for k in TEN_VUNG)
    rong = round(le + o + 10 * s + chu + 24 * s + font.getlength("100%") + le)
    cao = 2 * le + round(30 * s) + 3 * dong
    x0 = y0 = round(16 * s)
    x1, y1 = min(anh.shape[1], x0 + rong), min(anh.shape[0], y0 + cao)
    anh[y0:y1, x0:x1] = (anh[y0:y1, x0:x1] * 0.35).astype(np.uint8)

    pil = Image.fromarray(cv2.cvtColor(anh[y0:y1, x0:x1], cv2.COLOR_BGR2RGB))
    ve = ImageDraw.Draw(pil)
    ve.text((le, le - round(2 * s)), "Bản đồ mật độ", font=font_to,
            fill=(255, 255, 255))
    y = le + round(34 * s)
    for k in ("thua", "dat", "day"):
        b, g, r = MAU_TRANG_THAI[k]
        ve.rounded_rectangle((le, y, le + o, y + o), radius=round(4 * s),
                             fill=(r, g, b))
        ve.text((le + o + round(10 * s), y - round(3 * s)),
                f"{TEN_MAU[k]} · {TEN_VUNG[k]}", font=font, fill=(255, 255, 255))
        pt = f"{ti_le[k]}%"
        ve.text((rong - le - font.getlength(pt), y - round(3 * s)), pt,
                font=font, fill=(255, 255, 255))
        y += dong
    anh[y0:y1, x0:x1] = cv2.cvtColor(np.asarray(pil), cv2.COLOR_RGB2BGR)
    return anh


# ---------------------------------------------------------------------------
# KHUNG HINH VIDEO
# ---------------------------------------------------------------------------

def ve_khung_video(frame, items, so_trong_khung, tong_da_dem,
                   chi_so_khung, tong_khung):
    """
    Ve mot khung hinh video: to mask, vien, so ID tung cay, bang so goc tren.
    items: {"id" (so thu tu de ghi), "box", "poly"}
    """
    ds = []
    for it in items:
        poly = it.get("poly")
        if poly is not None and len(poly) >= 3:
            M = cv2.moments(np.asarray(poly, np.float32))
            tam = ((M["m10"] / M["m00"], M["m01"] / M["m00"]) if M["m00"]
                   else ((it["box"][0] + it["box"][2]) / 2,
                         (it["box"][1] + it["box"][3]) / 2))
        else:
            tam = ((it["box"][0] + it["box"][2]) / 2,
                   (it["box"][1] + it["box"][3]) / 2)
        ds.append({"so": it["id"], "poly": poly, "tam": tam, "box": it["box"]})

    frame = ve_cay(frame, ds)
    s = _ti_le(frame)
    return ve_bang(frame, [
        (f"Tổng: {tong_da_dem} cây", 34 * s, (120, 255, 120)),
        (f"Trong khung: {so_trong_khung}", 19 * s, (255, 255, 255)),
        (f"Khung hình: {chi_so_khung}/{tong_khung}", 16 * s, (200, 200, 200)),
    ], goc=(round(16 * s), round(16 * s)), le=round(14 * s))
