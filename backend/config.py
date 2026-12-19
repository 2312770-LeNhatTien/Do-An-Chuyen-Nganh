"""
Cau hinh he thong.
Sua o day, khong sua trong code xu ly.
"""
import os
from pathlib import Path

# --- Duong dan ---
THU_MUC_GOC = Path(__file__).parent
DUONG_DAN_MODEL = THU_MUC_GOC / "models" / "best.pt"
# Ban OpenVINO cua cung mo hinh, nhanh gap ~3 lan best.pt tren CPU, ket qua
# giong het. Dung cho ca anh, video va dem truc tiep. Khong co thu muc nay
# thi tu dung best.pt. Tao bang lenh (chay trong thu muc backend):
#   pip install openvino==2025.4.1
#   yolo export model=models/best.pt format=openvino dynamic=True
DUONG_DAN_MODEL_NHANH = THU_MUC_GOC / "models" / "best_openvino_model"

# Ban 3 lop hay nham bap cai voi sup lo (la giong nhau) nen dem thieu bap cai.
# Khu vuc xa lach, bap cai dung ban 2 lop cu, chi khu vuc sup lo dung ban 3 lop.
DUONG_DAN_MODEL_2LOP = THU_MUC_GOC / "models" / "hai_lop" / "best.pt"
DUONG_DAN_MODEL_2LOP_NHANH = THU_MUC_GOC / "models" / "hai_lop" / "best_openvino_model"
LOAI_DUNG_BAN_3LOP = {"sup_lo"}
DUONG_DAN_DB = THU_MUC_GOC / "du_lieu.db"
THU_MUC_ANH_RA = THU_MUC_GOC / "ket_qua"      # anh ket qua, ban do mat do
THU_MUC_VIDEO_RA = THU_MUC_GOC / "video_ra"   # video ket qua

# --- Tham so nhan dien ---
# --- Tang toc dem tren video (xem dem_cay.xu_ly_video) ---
FPS_XU_LY_VIDEO = 10     # so khung xu ly moi giay video
CANH_VIDEO_RA = 720      # canh dai khung khi xu ly va cua video ket qua
CO_ANH_VIDEO = 512       # kich thuoc dua vao mo hinh (anh va dem truc tiep van 640)
BO_THEO_DOI_VIDEO = "botsort.yaml"   # bo theo doi (tracker) dung cho video
# giai ma video bang card do hoa neu may ho tro (cv2.VIDEO_ACCELERATION_ANY = 1),
# khong ho tro thi OpenCV tu giai ma bang CPU
GIAI_MA_VIDEO = 1

CONF_MIN = 0.5
# nguoi dung chinh duoc nguong tin cay trong Cai dat cua app, trong khoang nay
TIN_CAY_MIN, TIN_CAY_MAX = 0.2, 0.9          # nguong tin cay toi thieu
LE_ANH = 0.03           # vung bien anh (3% chieu rong/cao)
DIEN_TICH_BIEN_MIN = 0.02   # dien tich toi thieu cua vung o bien

# --- Tham so tracking video ---
MIN_FRAME = 10          # so khung hinh toi thieu de giu mot ID

# --- Tham so dem truc tiep (camera realtime) ---
# Video quay san co ~30 khung/giay, con dien thoai gui qua Wi-Fi chi duoc
# khoang 3-5 khung/giay. Nguong 10 khung o video tuong duong 1/3 giay; o
# toc do 4 khung/giay thi 1/3 giay chua toi 2 khung. Lay 3 khung de con du
# bien loc ID rac. Giu nguong 10 thi cay phai nam trong khung 2-3 giay moi
# duoc dem, rat de bo sot cay.
MIN_FRAME_TRUC_TIEP = 3
# Gioi han so khung hinh giu lai de dung video ket qua sau khi dung dem
# (khoang 5 phut neu gui 5 khung/giay). Qua so nay van dem binh thuong,
# chi khong luu them khung vao video.
SO_KHUNG_LUU_TOI_DA = 1500

# --- Gioi han du lieu dau vao ---
ANH_TOI_DA_MB = 20          # anh tai len
ANH_TOI_DA_DIEM = 64_000_000  # so diem anh toi da (~64 MP), chan anh 'bom giai nen'
VIDEO_TOI_DA_MB = 300       # video tai len
KHUNG_TOI_DA_MB = 2         # mot khung hinh khi dem truc tiep
CANH_ANH_TOI_DA = 2048      # anh lon hon thi thu nho truoc khi xu ly
CHIEU_CAO_MIN_CM, CHIEU_CAO_MAX_CM = 120, 220
DIEN_TICH_MIN_M2, DIEN_TICH_MAX_M2 = 0.05, 10.0
MIN_FRAME_TOI_DA = 60

# --- Ban do mat do ---
# Do rong vung lam min, tinh theo khoang cach trong cay mong doi.
# 1.0 nghia la moi cay "loang" ra khoang mot khoang cach trong.
DO_RONG_LAM_MIN = 1.0
# Video va dem truc tiep: chia khu vuc thanh may doan de so mat do
SO_DOAN_VIDEO = 3

# --- Loai cay co san luc tao co so du lieu lan dau ---
# Sau lan chay dau tien, loai cay va nguong duoc quan ly ngay trong app
# (tai khoan quan ly), KHONG sua o day nua.
#
# Cach tinh nguong tu khoang cach trong:
#     mat do (cay/m2) = 10000 / (khoang cach hang cm x khoang cach cay cm)
# Vi du trong 20 x 20 cm  ->  10000 / 400 = 25 cay/m2
LOAI_RAU_BAN_DAU = {
    "xa_lach": {"ten": "Xà lách", "min": 20, "max": 25},
    "bap_cai": {"ten": "Bắp cải", "min": 4, "max": 6},
    "sup_lo":  {"ten": "Súp lơ",  "min": 3, "max": 5},
}

# --- Thong tin bo du lieu, hien o Cai dat > Mo hinh AI ---
# So lieu huan luyen (mAP, so epoch...) doc thang tu best.pt, khong ghi o day.
# Them loai cay moi thi sua lai cho dung.
BO_DU_LIEU = [
    {"ten": "xa_lach.zip", "loai_cay": "Xà lách", "so_anh": 81, "so_cay": 1300,
     "nguon": "Nhóm 12", "giay_phep": "Thuộc nhóm, dùng cho học tập"},
    {"ten": "bap_cai.zip", "loai_cay": "Bắp cải", "so_anh": 45, "so_cay": 1600,
     "nguon": "Nhóm 12", "giay_phep": "Thuộc nhóm, dùng cho học tập"},
    {"ten": "GrowliFlower", "loai_cay": "Súp lơ", "so_anh": 450, "so_cay": 1400,
     "nguon": "Kierdorf và cộng sự (2022)", "giay_phep": "Chưa công bố, dùng cho học tập"},
]

# --- Tai khoan ---
# Tai khoan quan ly duoc tao tu dong khi chua co nguoi dung nao.
# NHO DOI MAT KHAU sau lan dang nhap dau tien.
TAI_KHOAN_BAN_DAU = {
    "ten_dang_nhap": "admin",
    "mat_khau": "admin123",
    "ho_ten": "Quản lý",
}
SO_NGAY_GIU_DANG_NHAP = 30

# --- Dang nhap bang Google ---
# Ma "Web client ID" tao trong Google Cloud Console (APIs & Services >
# Credentials), dang 1234-abc.apps.googleusercontent.com. App lay ma nay tu
# may chu nen doi o day la xong, khong phai build lai app.
# De trong thi app an nut "Dang nhap bang Google".
GOOGLE_CLIENT_ID = os.environ.get(
    "GOOGLE_CLIENT_ID",
    "478061115312-stthc7tnr12abh1fqcup51hrfk19n0da.apps.googleusercontent.com")

# --- Uoc tinh dien tich khung hinh ---
# Anh khong mang thong tin khoang cach nen phai uoc tinh dien tich
# tu chieu cao nguoi chup.
# Nguoi duoi thang tay, dien thoai cach mat dat khoang:
#     D = chieu_cao_nguoi - 100 cm
# Goc mo camera dien thoai pho thong: ngang ~65 do, doc ~50 do
FOV_NGANG_DO = 65.0
FOV_DOC_DO = 50.0
BU_CHIEU_CAO_CM = 100.0
