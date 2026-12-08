"""
Kiem thu API tu dong. Chay khi may chu dang bat:

    python kiem_thu_api.py <ten_dang_nhap_quan_ly> <mat_khau> [anh_thu.jpg] [dia_chi]

Vi du:  python kiem_thu_api.py admin 123456 anh_ruong.jpg http://127.0.0.1:8000

Cac du lieu tao ra de thu (loai cay, vuon, khu vuc, tai khoan, lan do)
deu duoc xoa lai o cuoi.
"""
import sys

import cv2
import numpy as np
import requests

if len(sys.argv) < 3:
    sys.exit(__doc__)
TEN, MK = sys.argv[1], sys.argv[2]
ANH = sys.argv[3] if len(sys.argv) > 3 else None
URL = sys.argv[4] if len(sys.argv) > 4 else "http://127.0.0.1:8000"

dat = truot = 0


def kt(ten, dieu_kien):
    global dat, truot
    if dieu_kien:
        dat += 1
        print("  [DAT]  ", ten)
    else:
        truot += 1
        print("  [TRUOT]", ten)


def goi(phuong_thuc, duong, token=None, **kw):
    h = {"Authorization": f"Bearer {token}"} if token else {}
    return requests.request(phuong_thuc, URL + duong, headers=h, timeout=120, **kw)


def anh_jpg():
    if ANH:
        return open(ANH, "rb").read()
    anh = np.full((480, 640, 3), (60, 120, 60), np.uint8)   # anh xanh tron
    return cv2.imencode(".jpg", anh)[1].tobytes()


print("1. Dang nhap va phan quyen")
r = goi("POST", "/dang-nhap", json={"ten_dang_nhap": TEN, "mat_khau": MK})
kt("dang nhap quan ly", r.status_code == 200)
if r.status_code != 200:
    sys.exit("Khong dang nhap duoc, dung kiem thu")
ql = r.json()["token"]
kt("sai mat khau -> 401", goi("POST", "/dang-nhap", json={
    "ten_dang_nhap": TEN, "mat_khau": MK + "x"}).status_code == 401)
kt("khong co token -> 401", goi("GET", "/lan-do").status_code == 401)
kt("token sai -> 401", goi("GET", "/lan-do", "abc").status_code == 401)
kt("cau hinh khong can dang nhap", goi("GET", "/cau-hinh").status_code == 200)
if not goi("GET", "/cau-hinh").json().get("co_google"):
    kt("chua cai Google -> 503", goi("POST", "/dang-nhap-google",
       json={"id_token": "abc"}).status_code == 503)
else:
    kt("token Google gia -> 401", goi("POST", "/dang-nhap-google",
       json={"id_token": "abc"}).status_code == 401)

r = goi("POST", "/nguoi-dung", ql, json={"ten_dang_nhap": "nv_kiem_thu",
        "mat_khau": "123456", "ho_ten": "NV kiem thu"})
kt("tao tai khoan nhan vien", r.status_code == 200)
nv_id = r.json().get("id")
kt("trung ten dang nhap -> 400", goi("POST", "/nguoi-dung", ql, json={
    "ten_dang_nhap": "nv_kiem_thu", "mat_khau": "123456", "ho_ten": "x"}).status_code == 400)
kt("mat khau ngan -> 400", goi("POST", "/nguoi-dung", ql, json={
    "ten_dang_nhap": "nv_ngan", "mat_khau": "123", "ho_ten": "x"}).status_code == 400)
nv = goi("POST", "/dang-nhap", json={"ten_dang_nhap": "nv_kiem_thu",
         "mat_khau": "123456"}).json()["token"]
kt("vai tro mac dinh la nguoi dung",
   goi("GET", "/toi", nv).json().get("vai_tro") == "nguoi_dung")
kt("nhan vien them loai cay -> 403", goi("POST", "/loai-rau", nv, json={
    "ten": "X", "mat_do_min": 1, "mat_do_max": 2}).status_code == 403)
kt("nhan vien xem nguoi dung -> 403", goi("GET", "/nguoi-dung", nv).status_code == 403)

print("2. Danh muc loai cay, vuon, khu vuc")
for body, ten in [({"ten": "", "mat_do_min": 1, "mat_do_max": 2}, "ten trong"),
                  ({"ten": "T", "mat_do_min": 5, "mat_do_max": 3}, "min >= max"),
                  ({"ten": "T", "mat_do_min": -1, "mat_do_max": 3}, "mat do am"),
                  ({"ten": "T", "mat_do_min": 1, "mat_do_max": 999}, "mat do qua lon")]:
    kt(f"loai cay {ten} -> 400", goi("POST", "/loai-rau", ql, json=body).status_code == 400)
r = goi("POST", "/loai-rau", ql, json={"ten": "Rau kiem thu", "mat_do_min": 10,
        "mat_do_max": 20})
kt("them loai cay", r.status_code == 200)
ma = r.json().get("ma")
kt("sua loai cay", goi("PUT", f"/loai-rau/{ma}", ql, json={
    "ten": "Rau kiem thu", "mat_do_min": 12, "mat_do_max": 22}).status_code == 200)
kt("vuon ten trong -> 400", goi("POST", "/vuon", nv, json={"ten": " "}).status_code == 400)
r = goi("POST", "/vuon", nv, json={"ten": "Vuon kiem thu", "dia_chi": "Da Lat"})
kt("them vuon", r.status_code == 200)
vuon_id = r.json().get("id")
kt("trung ten vuon -> 400", goi("POST", "/vuon", nv, json={
    "ten": "Vuon kiem thu"}).status_code == 400)
kt("sua vuon", goi("PUT", f"/vuon/{vuon_id}", nv, json={
    "ten": "Vuon kiem thu 2"}).status_code == 200)
kt("nguoi khac khong thay vuon -> 404", goi("PUT", f"/vuon/{vuon_id}", ql, json={
    "ten": "X"}).status_code == 404)
kt("khu vuc ngay trong tuong lai -> 400", goi("POST", "/khu-vuc", ql, json={
    "ten": "KV", "loai_rau": ma, "ngay_trong": "2999-01-01"}).status_code == 400)
kt("khu vuc loai cay khong co -> 400", goi("POST", "/khu-vuc", ql, json={
    "ten": "KV", "loai_rau": "khong_co"}).status_code == 400)
r = goi("POST", "/khu-vuc", nv, json={"ten": "KV kiem thu", "loai_rau": ma,
        "vuon_id": vuon_id, "dien_tich": 5})
kt("nguoi dung them khu vuc vao vuon minh", r.status_code == 200)
kv_id = r.json().get("id")
kt("trung ten khu vuc trong vuon -> 400", goi("POST", "/khu-vuc", nv, json={
    "ten": "KV kiem thu", "loai_rau": ma, "vuon_id": vuon_id}).status_code == 400)
kt("khu vuc vao vuon nguoi khac -> 400", goi("POST", "/khu-vuc", ql, json={
    "ten": "KV", "loai_rau": ma, "vuon_id": vuon_id}).status_code == 400)
kt("nguoi khac khong xem duoc khu vuc -> 404",
   goi("GET", f"/khu-vuc/{kv_id}", ql).status_code == 404)
kt("danh sach khu vuc chi co cua minh",
   all(k["chu_id"] == goi("GET", "/toi", nv).json()["id"]
       for k in goi("GET", "/khu-vuc", nv).json()))
kt("xoa loai cay dang dung -> 400", goi("DELETE", f"/loai-rau/{ma}", ql).status_code == 400)

print("3. Dem cay tren anh va kiem tra du lieu dau vao")
form = {"khu_vuc_id": str(kv_id), "che_do_dien_tich": "chieu_cao",
        "chieu_cao_nguoi_cm": "165"}
kt("chieu cao 50 cm -> 400", goi("POST", "/dem-anh", nv, data=form | {
    "chieu_cao_nguoi_cm": "50"}, files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")}).status_code == 400)
kt("dien tich nhap tay 0 -> 400", goi("POST", "/dem-anh", nv, data=form | {
    "che_do_dien_tich": "nhap_tay", "dien_tich_m2": "0"},
    files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")}).status_code == 400)
kt("che do sai -> 400", goi("POST", "/dem-anh", nv, data=form | {
    "che_do_dien_tich": "abc"}, files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")}).status_code == 400)
kt("nguong tin cay 0.95 -> 400", goi("POST", "/dem-anh", nv, data=form | {
    "nguong_tin_cay": "0.95"}, files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")}).status_code == 400)
kt("tep khong phai anh -> 400", goi("POST", "/dem-anh", nv, data=form,
   files={"anh": ("a.jpg", b"khong phai anh", "image/jpeg")}).status_code == 400)
kt("tep rong -> 400", goi("POST", "/dem-anh", nv, data=form,
   files={"anh": ("a.jpg", b"", "image/jpeg")}).status_code == 400)
r = goi("POST", "/dem-anh", nv, data=form,
        files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")})
kt("dem anh hop le", r.status_code == 200)
ld = r.json() if r.status_code == 200 else {}
kt("ket qua co so cay, loai cay, mat do, trang thai",
   all(k in ld for k in ("so_cay", "loai_rau", "mat_do", "trang_thai")))
kt("khu vuc nguoi khac -> 400", goi("POST", "/dem-anh", ql, data=form,
   files={"anh": ("a.jpg", anh_jpg(), "image/jpeg")}).status_code == 400)
if ld.get("id"):
    r = goi("PUT", f"/lan-do/{ld['id']}", nv, json={"khu_vuc_id": kv_id,
            "ghi_chu": "Luong 1 - giua"})
    kt("sua ghi chu lan do", r.status_code == 200 and r.json()["ghi_chu"] == "Luong 1 - giua")
    kt("nguoi khac khong sua duoc lan do -> 404", goi("PUT", f"/lan-do/{ld['id']}", ql,
       json={"ghi_chu": "x"}).status_code == 404)
    kt("nguoi khac khong xem duoc lan do -> 404",
       goi("GET", f"/lan-do/{ld['id']}", ql).status_code == 404)
print(f"         so cay = {ld.get('so_cay')}, loai cay = {ld.get('ten_loai_rau')}, "
      f"mat do = {ld.get('mat_do')}, trang thai = {ld.get('trang_thai')}")

print("4. Thong ke, canh bao, bao cao")
kt("lich su lan do", goi("GET", "/lan-do", nv).status_code == 200)
kt("lich su chi co cua minh", len(goi("GET", "/lan-do", nv).json()) == (1 if ld else 0))
kt("thong tin mo hinh AI", "loai_cay" in goi("GET", "/mo-hinh", nv).json())
kt("thong ke", goi("GET", "/thong-ke", nv).status_code == 200)
kt("dien bien khu vuc", goi("GET", f"/khu-vuc/{kv_id}/dien-bien", nv).status_code == 200)
kt("canh bao", goi("GET", "/canh-bao", nv).status_code == 200)
for dd in ("csv", "pdf", "zip"):
    r = goi("GET", f"/bao-cao/xuat?dinh_dang={dd}&khu_vuc_id={kv_id}", nv)
    kt(f"xuat bao cao {dd}", r.status_code == 200 and len(r.content) > 0)
kt("dinh dang bao cao sai -> 400",
   goi("GET", "/bao-cao/xuat?dinh_dang=doc", nv).status_code == 400)
kt("ngay bao cao sai -> 400",
   goi("GET", "/bao-cao/xuat?dinh_dang=csv&tu_ngay=abc", nv).status_code == 400)
kt("anh thu nho chan ../ -> 404",
   goi("GET", "/thu-nho/..%2F..%2Fdu_lieu.db").status_code == 404)

print("5. Don dep")
if ld.get("id"):
    kt("xoa lan do", goi("DELETE", f"/lan-do/{ld['id']}", nv).status_code == 200)
kt("xoa khu vuc", goi("DELETE", f"/khu-vuc/{kv_id}", nv).status_code == 200)
kt("xoa vuon", goi("DELETE", f"/vuon/{vuon_id}", nv).status_code == 200)
kt("xoa loai cay", goi("DELETE", f"/loai-rau/{ma}", ql).status_code == 200)
kt("xoa tai khoan nhan vien", goi("DELETE", f"/nguoi-dung/{nv_id}", ql).status_code == 200)

print(f"\nKet qua: {dat} dat, {truot} truot")
sys.exit(1 if truot else 0)
