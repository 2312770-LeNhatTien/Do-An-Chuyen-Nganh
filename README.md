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

1. Ở màn hình đăng nhập bấm biểu tượng kết nối góc trên bên phải, nhập địa chỉ máy chủ, ví dụ `http://192.168.1.10:8000`, bấm **Thử kết nối** rồi **Lưu**.
2. Bấm **Đăng nhập bằng Google** (cần làm mục 5b trước), hoặc bấm **Đăng nhập bằng tên đăng nhập** và dùng `admin / admin123`.
3. Mỗi tài khoản là chủ vườn của mình. Vào **Cài đặt > Vườn và khu vực** tạo vườn và các khu vực, rồi về Trang chủ để quét trực tiếp, chụp ảnh hoặc chọn video.

## 5b. Bật đăng nhập bằng Google (làm một lần)

1. Vào https://console.cloud.google.com, tạo project mới (ví dụ `dem-cay`).
2. **APIs & Services > OAuth consent screen**: chọn **External**, điền tên app và email, phần Scopes để mặc định (email, profile). Xong bấm **Publish app** để tài khoản Google nào cũng đăng nhập được (để Testing thì chỉ email được thêm vào danh sách test mới vào được).
3. **APIs & Services > Credentials > Create credentials > OAuth client ID**, tạo 2 cái:
   - Loại **Web application**, đặt tên gì cũng được. Copy **Client ID** (dạng `...apps.googleusercontent.com`).
   - Loại **Android**: Package name `com.dlu.dacn.app_tam`, SHA-1 lấy bằng lệnh:
     ```
     cd app_tam\android
     gradlew signingReport
     ```
     Lấy dòng `SHA1` của `Variant: debug`. Máy mỗi bạn có SHA-1 khác nhau, mỗi người thêm một client Android (cùng package name, khác SHA-1).
4. Mở `backend/config.py`, dán Client ID loại **Web** vào:
   ```python
   GOOGLE_CLIENT_ID = os.environ.get("GOOGLE_CLIENT_ID", "1234-abc.apps.googleusercontent.com")
   ```
5. Chạy lại máy chủ. App tự lấy mã từ máy chủ, không cần build lại app.

Máy tính chạy máy chủ phải có Internet để kiểm tra đăng nhập với Google.

## 6. Kiểm thử API (tùy chọn)

Khi máy chủ đang chạy, mở terminal khác:

```
cd backend
moitruong\Scripts\activate
python kiem_thu_api.py admin admin123
```

Kết quả đúng là `60 dat, 0 truot`.

## Lỗi hay gặp

- **App báo không kết nối được**: kiểm tra điện thoại và máy tính cùng Wi-Fi, đúng IP, đã mở cổng 8000.
- **Đăng nhập Google báo lỗi ngay khi chọn tài khoản**: thường do chưa thêm SHA-1 của máy mình vào client Android, hoặc sai package name.
- **Flutter báo Out of memory**: tắt bớt Chrome, Android Studio rồi chạy `taskkill /F /IM java.exe` và `taskkill /F /IM dart.exe`, sau đó `flutter run` lại.
- **pip cài numpy lỗi**: đang dùng Python quá mới, cài Python 3.11 rồi tạo lại `moitruong`.
