# Đồ án chuyên ngành - Ứng dụng đếm cây rau và giám sát mật độ

Nhóm 12 - Trường Đại học Đà Lạt

Hệ thống gồm 2 phần:
- `backend`: máy chủ FastAPI + mô hình YOLO11n-seg (đếm cây, theo dõi, tính mật độ, xuất báo cáo)
- `app_tam`: ứng dụng Flutter chạy trên điện thoại Android

Mô hình đã train sẵn nằm ở `backend/models/best.pt` (nhận 2 loại: xà lách, bắp cải).

## 1. Cần cài trước

- Python 3.11 (bản 3.12 trở lên có thể lỗi khi cài numpy 1.26)
- Flutter SDK + Android Studio (để có Android SDK), hoặc chỉ cần file APK nếu không sửa app
- Git
- Điện thoại Android và máy tính **dùng chung một mạng Wi-Fi**

## 2. Tải code về

```
git clone https://github.com/2312770-LeNhatTien/Do-An-Chuyen-Nganh.git
cd Do-An-Chuyen-Nganh
```

## 3. Chạy máy chủ (backend)

Mở terminal (Windows dùng cmd hoặc PowerShell):

```
cd backend
python -m venv moitruong
moitruong\Scripts\activate
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
```

- Lần đầu chạy sẽ tự tạo file `du_lieu.db` và tài khoản quản lý: **admin / admin123** (nhớ đổi mật khẩu).
- Thấy dòng `Đã nạp mô hình: ...` và `Uvicorn running on http://0.0.0.0:8000` là chạy được.
- Máy có card NVIDIA thì cài thêm torch bản GPU cho nhanh (lệnh có ghi trong `requirements.txt`). Không có thì vẫn chạy bằng CPU.

Xem địa chỉ IP của máy tính:

```
ipconfig
```

Lấy dòng `IPv4 Address` của card Wi-Fi, ví dụ `192.168.1.10`.

Nếu điện thoại không kết nối được thì mở cổng 8000 trên tường lửa (chạy cmd bằng quyền Administrator):

```
netsh advfirewall firewall add rule name="DemCay 8000" dir=in action=allow protocol=TCP localport=8000
```

## 4. Chạy ứng dụng (app_tam)

Cắm điện thoại vào máy (bật Gỡ lỗi USB trong Tùy chọn nhà phát triển), rồi:

```
cd app_tam
flutter pub get
flutter run
```

Muốn tạo file cài đặt để gửi cho người khác:

```
flutter build apk --release
```

File APK nằm ở `app_tam\build\app\outputs\flutter-apk\app-release.apk`.

## 5. Đăng nhập trên app

1. Ở màn hình đăng nhập nhập địa chỉ máy chủ, ví dụ `http://192.168.1.10:8000`, bấm **Thử kết nối**.
2. Đăng nhập bằng `admin / admin123`.
3. Vào **Cài đặt > Khu vực** tạo khu vực trồng, rồi về Trang chủ để quét trực tiếp, chụp ảnh hoặc chọn video.

## 6. Kiểm thử API (tùy chọn)

Khi máy chủ đang chạy, mở terminal khác:

```
cd backend
moitruong\Scripts\activate
python kiem_thu_api.py admin admin123
```

Kết quả đúng là `41 dat, 0 truot`.

## Lỗi hay gặp

- **App báo không kết nối được**: kiểm tra điện thoại và máy tính cùng Wi-Fi, đúng IP, đã mở cổng 8000.
- **Flutter báo Out of memory**: tắt bớt Chrome, Android Studio rồi chạy `taskkill /F /IM java.exe` và `taskkill /F /IM dart.exe`, sau đó `flutter run` lại.
- **pip cài numpy lỗi**: đang dùng Python quá mới, cài Python 3.11 rồi tạo lại `moitruong`.
