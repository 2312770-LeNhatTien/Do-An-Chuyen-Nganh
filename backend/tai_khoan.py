"""
Tai khoan, dang nhap va phan quyen.

BAM MAT KHAU
    Khong luu mat khau goc. Dung PBKDF2-SHA256 co san trong Python (khong
    can cai them thu vien), moi mat khau mot chuoi "muoi" ngau nhien rieng,
    lap 200.000 lan de do mat khau bang cach thu lien tuc rat cham.
    Luu dang:  pbkdf2_sha256$200000$<muoi>$<ket qua bam>

DANG NHAP BANG GOOGLE (cach chinh)
    App mo hop chon tai khoan Google, Google tra cho app mot "ID token" da
    ky. App gui token len /dang-nhap-google, may chu hoi thu vien google-auth
    xem chu ky co dung cua Google va dung ma client cua minh khong, roi lay
    email, ten, anh. Email lan dau thay thi tu tao tai khoan (vai tro nguoi
    dung, kem mot vuon trong). Mat khau Google khong bao gio qua may chu.

DANG NHAP BANG MAT KHAU (tai khoan admin, demo khi khong co mang)
    Dang nhap dung thi may chu sinh mot ma ngau nhien (token), luu vao bang
    phien_dang_nhap kem han su dung. App gui ma nay o moi yeu cau:
        Authorization: Bearer <token>
    Dang xuat, doi mat khau hoac bi khoa tai khoan thi ma bi xoa.

PHAN QUYEN
    Moi tai khoan la chu vuon cua minh: chi thay vuon, khu vuc, lan do,
    canh bao cua minh.
    quan_ly     them: quan ly nguoi dung, loai cay va nguong mat do
    nguoi_dung  dung app binh thuong
"""
import hashlib
import hmac
import secrets
import sqlite3
from datetime import datetime, timedelta

from fastapi import APIRouter, Depends, Header, HTTPException, Query
from pydantic import BaseModel

import config
import db

SO_LAN_LAP = 200_000
VAI_TRO = {"quan_ly": "Quản lý", "nguoi_dung": "Người dùng"}


# ---------------------------------------------------------------------------
# MAT KHAU VA TOKEN
# ---------------------------------------------------------------------------

def bam_mat_khau(mat_khau: str) -> str:
    muoi = secrets.token_hex(16)
    kq = hashlib.pbkdf2_hmac("sha256", mat_khau.encode(), muoi.encode(),
                             SO_LAN_LAP).hex()
    return f"pbkdf2_sha256${SO_LAN_LAP}${muoi}${kq}"


def kiem_tra_mat_khau(mat_khau: str, da_bam: str) -> bool:
    try:
        _, lap, muoi, kq = da_bam.split("$")
        thu = hashlib.pbkdf2_hmac("sha256", mat_khau.encode(), muoi.encode(),
                                  int(lap)).hex()
    except ValueError:
        return False
    # so sanh thoi gian khong doi, tranh doan mat khau qua thoi gian phan hoi
    return hmac.compare_digest(thu, kq)


def _lay_token(authorization, token_query):
    if authorization and authorization.lower().startswith("bearer "):
        return authorization[7:].strip()
    return token_query


def nguoi_dung_hien_tai(authorization: str | None = Header(None),
                        token: str | None = Query(None)):
    """
    Dependency cua FastAPI: bat buoc dang nhap.
    Nhan token o header, hoac o tham so ?token= (dung khi mo bao cao CSV
    tren trinh duyet, noi khong gan duoc header).
    """
    t = _lay_token(authorization, token)
    nd = db.nguoi_dung_theo_token(t) if t else None
    if nd is None:
        raise HTTPException(401, "Phiên đăng nhập đã hết, hãy đăng nhập lại")
    nd["token"] = t
    return nd


def can_quan_ly(nd=Depends(nguoi_dung_hien_tai)):
    """Dependency: chi tai khoan quan ly."""
    if nd["vai_tro"] != "quan_ly":
        raise HTTPException(403, "Chỉ tài khoản quản lý mới làm được việc này")
    return nd


def nguoi_dung_tu_token(token: str | None):
    """Dung cho WebSocket (khong dung duoc Depends nhu API thuong)."""
    return db.nguoi_dung_theo_token(token) if token else None


# ---------------------------------------------------------------------------
# API
# ---------------------------------------------------------------------------

router = APIRouter(tags=["Tài khoản"])


class DangNhap(BaseModel):
    ten_dang_nhap: str
    mat_khau: str


class DoiMatKhau(BaseModel):
    mat_khau_cu: str
    mat_khau_moi: str


class NguoiDungMoi(BaseModel):
    ten_dang_nhap: str
    mat_khau: str
    ho_ten: str
    vai_tro: str = "nguoi_dung"


class DangNhapGoogle(BaseModel):
    id_token: str


class SuaNguoiDung(BaseModel):
    ho_ten: str | None = None
    vai_tro: str | None = None
    dang_hoat_dong: bool | None = None
    mat_khau: str | None = None      # de trong = khong doi


def _cong_khai(nd):
    """Bo cac truong khong gui cho app."""
    kq = {k: nd[k] for k in ("id", "ten_dang_nhap", "ho_ten", "vai_tro",
                             "dang_hoat_dong", "ngay_tao", "email", "anh")
          if k in nd}
    if "co_mat_khau" in nd:
        kq["co_mat_khau"] = bool(nd["co_mat_khau"])
    elif "mat_khau" in nd:
        kq["co_mat_khau"] = bool(nd["mat_khau"])
    return kq | {"ten_vai_tro": VAI_TRO.get(nd["vai_tro"], nd["vai_tro"])}


def _kiem_tra_mat_khau_moi(mk: str):
    if len(mk) < 6:
        raise HTTPException(400, "Mật khẩu phải có ít nhất 6 ký tự")


@router.post("/dang-nhap")
def dang_nhap(body: DangNhap):
    nd = db.tim_nguoi_dung_theo_ten(body.ten_dang_nhap)
    # cung mot thong bao cho sai ten va sai mat khau, khong lo ten nao co that
    if nd is None or not kiem_tra_mat_khau(body.mat_khau, nd["mat_khau"]):
        raise HTTPException(401, "Sai tên đăng nhập hoặc mật khẩu")
    return _cap_phien(nd)


def _cap_phien(nd):
    if not nd["dang_hoat_dong"]:
        raise HTTPException(403, "Tài khoản đã bị khoá, liên hệ quản lý")
    token = secrets.token_urlsafe(32)
    het_han = (datetime.now() + timedelta(days=config.SO_NGAY_GIU_DANG_NHAP)
               ).isoformat(timespec="seconds")
    db.tao_phien(token, nd["id"], het_han)
    return {"token": token, "nguoi_dung": _cong_khai(db.lay_nguoi_dung(nd["id"]))}


def _kiem_tra_token_google(token):
    """Tra ve thong tin tai khoan neu token do Google ky cho dung app nay."""
    from google.auth.transport import requests as g_requests
    from google.oauth2 import id_token
    try:
        return id_token.verify_oauth2_token(token, g_requests.Request(),
                                            config.GOOGLE_CLIENT_ID)
    except ValueError:
        raise HTTPException(401, "Đăng nhập Google không hợp lệ, thử lại")
    except Exception:
        raise HTTPException(503, "Máy chủ không kết nối được Google để "
                                 "kiểm tra. Kiểm tra mạng của máy tính.")


@router.post("/dang-nhap-google")
def dang_nhap_google(body: DangNhapGoogle):
    """Đăng nhập bằng tài khoản Google bất kỳ. Lần đầu thì tự tạo tài khoản."""
    if not config.GOOGLE_CLIENT_ID:
        raise HTTPException(503, "Máy chủ chưa cài mã Google (GOOGLE_CLIENT_ID)")
    tt = _kiem_tra_token_google(body.id_token)
    email = (tt.get("email") or "").lower()
    if not email or not tt.get("email_verified", False):
        raise HTTPException(401, "Tài khoản Google chưa xác minh email")
    sub, ten, anh = tt["sub"], tt.get("name") or email.split("@")[0], tt.get("picture")

    nd = db.tim_nguoi_dung_google(sub, email)
    if nd is None:
        nd = db.lay_nguoi_dung(db.them_nguoi_dung_google(sub, email, ten, anh),
                               kem_mat_khau=True)
    else:
        db.cap_nhat_google(nd["id"], sub, email, anh)
    return _cap_phien(nd)


@router.post("/dang-xuat")
def dang_xuat(nd=Depends(nguoi_dung_hien_tai)):
    db.xoa_phien(nd["token"])
    return {"ok": True}


@router.get("/toi")
def toi(nd=Depends(nguoi_dung_hien_tai)):
    return _cong_khai(nd)


@router.post("/doi-mat-khau")
def doi_mat_khau(body: DoiMatKhau, nd=Depends(nguoi_dung_hien_tai)):
    day_du = db.lay_nguoi_dung(nd["id"], kem_mat_khau=True)
    if not day_du["mat_khau"]:
        raise HTTPException(400, "Tài khoản Google không dùng mật khẩu")
    if not kiem_tra_mat_khau(body.mat_khau_cu, day_du["mat_khau"]):
        raise HTTPException(400, "Mật khẩu hiện tại không đúng")
    _kiem_tra_mat_khau_moi(body.mat_khau_moi)
    # doi mat khau se dang xuat moi thiet bi, ke ca thiet bi nay
    db.sua_nguoi_dung(nd["id"], mat_khau=bam_mat_khau(body.mat_khau_moi))
    return {"ok": True}


# --- quan ly nguoi dung (chi quan ly) ---

@router.get("/nguoi-dung")
def danh_sach(_=Depends(can_quan_ly)):
    return [_cong_khai(x) | {"so_lan_do": x["so_lan_do"], "so_vuon": x["so_vuon"]}
            for x in db.danh_sach_nguoi_dung()]


@router.post("/nguoi-dung")
def them(body: NguoiDungMoi, _=Depends(can_quan_ly)):
    ten = body.ten_dang_nhap.strip()
    if len(ten) < 3 or not all(c.isalnum() or c in "._" for c in ten):
        raise HTTPException(400, "Tên đăng nhập từ 3 ký tự, chỉ gồm chữ không "
                                 "dấu, số, dấu chấm hoặc gạch dưới")
    if not body.ho_ten.strip():
        raise HTTPException(400, "Chưa nhập họ tên")
    if body.vai_tro not in VAI_TRO:
        raise HTTPException(400, "Vai trò không hợp lệ")
    _kiem_tra_mat_khau_moi(body.mat_khau)
    try:
        moi = db.them_nguoi_dung(ten, bam_mat_khau(body.mat_khau),
                                 body.ho_ten, body.vai_tro)
    except sqlite3.IntegrityError:
        raise HTTPException(400, f"Tên đăng nhập '{ten}' đã có người dùng")
    return _cong_khai(db.lay_nguoi_dung(moi))


@router.put("/nguoi-dung/{nguoi_dung_id}")
def sua(nguoi_dung_id: int, body: SuaNguoiDung, _=Depends(can_quan_ly)):
    nd = db.lay_nguoi_dung(nguoi_dung_id)
    if nd is None:
        raise HTTPException(404, "Không tìm thấy người dùng")
    if body.vai_tro is not None and body.vai_tro not in VAI_TRO:
        raise HTTPException(400, "Vai trò không hợp lệ")

    # khong de trang trai mat het quan ly: tu ha quyen, tu khoa minh...
    mat_quyen = (body.vai_tro == "nguoi_dung") or (body.dang_hoat_dong is False)
    if (mat_quyen and nd["vai_tro"] == "quan_ly"
            and db.dem_quan_ly_con_hoat_dong(tru_id=nguoi_dung_id) == 0):
        raise HTTPException(400, "Phải còn ít nhất một tài khoản quản lý")

    mk = None
    if body.mat_khau:
        _kiem_tra_mat_khau_moi(body.mat_khau)
        mk = bam_mat_khau(body.mat_khau)
    db.sua_nguoi_dung(
        nguoi_dung_id,
        ho_ten=body.ho_ten.strip() if body.ho_ten else None,
        vai_tro=body.vai_tro,
        dang_hoat_dong=(None if body.dang_hoat_dong is None
                        else int(body.dang_hoat_dong)),
        mat_khau=mk)
    return _cong_khai(db.lay_nguoi_dung(nguoi_dung_id))


@router.delete("/nguoi-dung/{nguoi_dung_id}")
def xoa(nguoi_dung_id: int, ql=Depends(can_quan_ly)):
    if nguoi_dung_id == ql["id"]:
        raise HTTPException(400, "Không tự xoá tài khoản đang đăng nhập")
    nd = next((x for x in db.danh_sach_nguoi_dung()
               if x["id"] == nguoi_dung_id), None)
    if nd is None:
        raise HTTPException(404, "Không tìm thấy người dùng")
    if nd["so_lan_do"] > 0:
        raise HTTPException(400, f"Người này đã có {nd['so_lan_do']} lần đo. "
                                 "Hãy khoá tài khoản thay vì xoá để giữ lịch sử.")
    if (nd["vai_tro"] == "quan_ly"
            and db.dem_quan_ly_con_hoat_dong(tru_id=nguoi_dung_id) == 0):
        raise HTTPException(400, "Phải còn ít nhất một tài khoản quản lý")
    db.xoa_nguoi_dung(nguoi_dung_id)
    return {"ok": True}
