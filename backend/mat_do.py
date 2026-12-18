"""
Tinh mat do, ban do mat do, do che phu va sinh canh bao.
"""
import math

import cv2
import numpy as np

import config


# ---------------------------------------------------------------------------
# UOC TINH DIEN TICH KHUNG HINH
# ---------------------------------------------------------------------------

def dien_tich_tu_chieu_cao(chieu_cao_nguoi_cm):
    """
    Uoc tinh dien tich vung dat lot vao anh, tu chieu cao nguoi chup.

    Hinh hoc: khi camera cach mat dat khoang D, vung dat lot vao khung hinh
    co kich thuoc:
        rong = 2 * D * tan(FOV_ngang / 2)
        cao  = 2 * D * tan(FOV_doc / 2)

    Khoang cach D uoc tinh tu chieu cao nguoi dung khi duoi thang tay
    huong xuong: D = chieu_cao - 100 cm.

    HAN CHE: day chi la uoc tinh. Do cao thuc te dao dong theo tu the, ma
    dien tich ti le voi BINH PHUONG do cao - lech 10% do cao lam dien tich
    lech 21%.
    """
    D_m = max(0.2, (chieu_cao_nguoi_cm - config.BU_CHIEU_CAO_CM) / 100.0)
    rong = 2 * D_m * math.tan(math.radians(config.FOV_NGANG_DO / 2))
    cao = 2 * D_m * math.tan(math.radians(config.FOV_DOC_DO / 2))
    return rong * cao


# ---------------------------------------------------------------------------
# MAT DO VA DANH GIA
# ---------------------------------------------------------------------------

def tinh_mat_do(so_cay, dien_tich_m2):
    """Mat do = so cay / dien tich. Tra ve None neu chua biet dien tich."""
    if not dien_tich_m2 or dien_tich_m2 <= 0:
        return None
    return so_cay / dien_tich_m2


def danh_gia(mat_do, loai_rau: dict):
    """
    So mat do voi nguong cua loai cay (lay tu co so du lieu).

    Tra ve dict: trang_thai, thong_bao, nguong_min, nguong_max
        trang_thai: 'thua' | 'dat' | 'day' | 'chua_ro'
    """
    tmin, tmax = loai_rau["mat_do_min"], loai_rau["mat_do_max"]

    if mat_do is None:
        return {"trang_thai": "chua_ro",
                "thong_bao": "Chưa đo được diện tích nên chưa tính được mật độ",
                "nguong_min": tmin, "nguong_max": tmax}

    if mat_do < tmin:
        tt, tb = "thua", "Trồng thưa. Còn chỗ trống, nên dặm thêm cây."
    elif mat_do > tmax:
        tt, tb = "day", "Trồng dày. Cây dễ thiếu nắng và bí gió."
    else:
        tt, tb = "dat", "Mật độ vừa. Cây có đủ chỗ phát triển."

    return {"trang_thai": tt, "thong_bao": tb,
            "nguong_min": tmin, "nguong_max": tmax}


def goi_y(mat_do, tmin, tmax, dt_khu_vuc=None, dt_chup=None):
    """
    Goi y viec can lam: dam them hay tia bot khoang bao nhieu cay.

    So cay = phan mat do thieu (hoac thua) x dien tich. Co dien tich ca khu
    vuc thi tinh cho ca khu vuc, khong thi chi tinh cho vung vua chup.
    Mat do do tren vung chup nen so cay cho ca khu vuc chi la uoc tinh.
    """
    if mat_do is None or not tmax:
        return None
    if tmin <= mat_do <= tmax:
        return {"hanh_dong": "giu", "so_cay": 0,
                "noi_dung": "Mật độ đang vừa, chưa cần dặm hay tỉa."}

    dt = dt_khu_vuc or dt_chup
    if not dt or dt <= 0:
        return None
    ca_khu = bool(dt_khu_vuc)
    thua = mat_do < tmin
    so = round(((tmin - mat_do) if thua else (mat_do - tmax)) * dt)
    viec = "trồng dặm" if thua else "tỉa bớt"
    if so < 1:
        return {"hanh_dong": "theo_doi", "so_cay": 0,
                "noi_dung": f"Chỉ hơi {'thưa' if thua else 'dày'}, "
                            f"chưa cần {viec}. Đo lại lần sau để theo dõi."}

    def so_vn(x):
        return f"{x:g}".replace(".", ",")

    pham_vi = (f"cả khu vực ({so_vn(dt)} m²)" if ca_khu
               else f"vùng đã chụp ({so_vn(round(dt, 1))} m²)")
    nd = f"Nên {viec} khoảng {so} cây cho {pham_vi}."
    return {"hanh_dong": "dam" if thua else "tia", "so_cay": so,
            "ca_khu_vuc": ca_khu, "noi_dung": nd}


# ---------------------------------------------------------------------------
# DO CHE PHU
# ---------------------------------------------------------------------------

def do_che_phu(polys, w_anh, h_anh):
    """
    Phan tram mat dat bi la phu, tinh tu mask phan vung.

    Day la cho dung den mask: dem cay thi chi can khung hoac diem tam, con
    do che phu thi phai biet chinh xac vien la. Cay lon dan qua tung tuan
    thi do che phu tang dan - dung nghia "giam sat mat do phat trien".
    Khong can uoc tinh dien tich nen chinh xac hon mat do.

    Dung TAT CA vung mo hinh nhan ra (ke ca la tho vao tu mep anh), vi la o
    mep van dang che dat.
    """
    if w_anh <= 0 or h_anh <= 0:
        return 0.0
    f = min(1.0, 640 / max(w_anh, h_anh))       # ve tren luoi nho cho nhanh
    ws, hs = max(1, round(w_anh * f)), max(1, round(h_anh * f))
    nen = np.zeros((hs, ws), np.uint8)
    for p in polys:
        if p is not None and len(p) >= 3:
            cv2.fillPoly(nen, [np.round(np.asarray(p) * f).astype(np.int32)], 1)
    return round(float(nen.mean()) * 100, 1)


# ---------------------------------------------------------------------------
# BAN DO MAT DO
# ---------------------------------------------------------------------------

def ban_do_mat_do(tams, w_anh, h_anh, dien_tich_m2, loai_rau: dict):
    """
    Uoc tinh mat do tai TUNG CHO trong khung hinh (cay/m2).

    CACH LAM - uoc luong mat do nhan (kernel density):
        Moi cay duoc "loang" ra thanh mot vet hinh chuong (Gauss) rong
        khoang mot khoang cach trong cay. Cong tat ca vet lai, cho nao
        nhieu cay gan nhau thi cao, cho trong thi thap. Doi ra cay/m2 nho
        biet dien tich khung hinh.

    HIEU CHINH MEP: o mep anh, mot nua vet nam ngoai khung nen mat do bi
        thap gia. Chia cho phan vet nam trong khung de bu lai, tranh viec
        mep anh luc nao cung bao "thua".

    Tra ve None neu chua biet dien tich. Nguoc lai tra ve dict:
        mat_do:  mang 2 chieu (luoi nho), cay/m2 tai tung o
        ti_le:   % dien tich khung hinh thua / vua / day
    """
    if not dien_tich_m2 or dien_tich_m2 <= 0:
        return None

    f = 160 / max(w_anh, h_anh)                 # luoi nho, canh dai 160 o
    ws, hs = max(1, round(w_anh * f)), max(1, round(h_anh * f))
    o_moi_m2 = ws * hs / dien_tich_m2

    md_giua = (loai_rau["mat_do_min"] + loai_rau["mat_do_max"]) / 2
    khoang_cach = math.sqrt(o_moi_m2 / md_giua)  # khoang cach trong, tinh bang o
    sigma = max(1.0, khoang_cach * config.DO_RONG_LAM_MIN)
    k = min(int(sigma * 3) * 2 + 1, 2 * max(ws, hs) + 1)

    diem = np.zeros((hs, ws), np.float32)
    for cx, cy in tams:
        i = min(hs - 1, max(0, int(cy * f)))
        j = min(ws - 1, max(0, int(cx * f)))
        diem[i, j] += 1

    vet = cv2.GaussianBlur(diem, (k, k), sigma, borderType=cv2.BORDER_CONSTANT)
    phan_trong = cv2.GaussianBlur(np.ones_like(diem), (k, k), sigma,
                                  borderType=cv2.BORDER_CONSTANT)
    mat_do = vet / np.maximum(phan_trong, 1e-3) * o_moi_m2

    thua = mat_do < loai_rau["mat_do_min"]
    day = mat_do > loai_rau["mat_do_max"]
    n = mat_do.size
    return {
        "mat_do": mat_do,
        "ti_le": {
            "thua": round(float(thua.sum()) / n * 100),
            "dat": round(float((~thua & ~day).sum()) / n * 100),
            "day": round(float(day.sum()) / n * 100),
        },
    }


def mat_do_theo_doan(dem_moi_khung, dien_tich_m2, loai_rau: dict, so_doan=None):
    """
    Video / dem truc tiep: chia qua trinh quay thanh vai doan (dau, giua,
    cuoi khu vuc) va tinh mat do trung binh tung doan.

    Gia dinh nguoi quay di deu tay nen thu tu khung hinh ung voi vi tri
    doc khu vuc. Moi khung hinh ung voi cung dien tich (giu do cao khong doi).
    """
    so_doan = so_doan or config.SO_DOAN_VIDEO
    if not dien_tich_m2 or len(dem_moi_khung) < so_doan * 2:
        return []
    ten = (["Đoạn đầu", "Đoạn giữa", "Đoạn cuối"] if so_doan == 3
           else [f"Đoạn {i + 1}" for i in range(so_doan)])
    kq = []
    for t, phan in zip(ten, np.array_split(np.asarray(dem_moi_khung, float),
                                           so_doan)):
        md = float(phan.mean()) / dien_tich_m2
        kq.append({"ten": t, "mat_do": round(md, 1),
                   "trang_thai": danh_gia(md, loai_rau)["trang_thai"]})
    return kq
