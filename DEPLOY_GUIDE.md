# Hướng dẫn Deploy Backend & Build APK thực tế — Budget Planner

## 1. Deploy Backend (`budget-planner-backend`)

### Cách 1: Render.com (Nhanh nhất, miễn phí, có sẵn `render.yaml`)
1. Đẩy thư mục `budget-planner-backend` lên GitHub (file `serviceAccountKey.json` và `.env` đã có trong `.gitignore`, không bị lộ).
2. Vào [render.com](https://render.com) → **New + → Web Service** → chọn repo của bạn:
   - **Root Directory:** `budget-planner-backend`
   - **Build Command:** `npm ci && npm run build`
   - **Start Command:** `npm start`
   - **Health Check Path:** `/health`
3. Trong mục **Environment Variables**, thêm:
   - `NODE_ENV` = `production`
   - `DEV_AUTH_BYPASS` = `false`
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = *(mở file `serviceAccountKey.json`, dán toàn bộ nội dung JSON vào)*
4. Bấm **Deploy** → kiểm tra `https://<domain-cua-ban>.onrender.com/health` trả về `"success": true`.

### Cách 2: Railway / Fly.io / VPS (Docker)
- Đã có sẵn `budget-planner-backend/Dockerfile`. Chỉ cần chọn deploy bằng Dockerfile và nạp biến `FIREBASE_SERVICE_ACCOUNT_JSON`.

### Cấu hình đăng nhập bằng tên và OTP email

- Bật phương thức Email/Password trong Firebase Authentication. Đặt `FIREBASE_WEB_API_KEY` bằng khóa của cùng dự án Firebase với app và tài khoản dịch vụ. [Firebase Auth REST API](https://firebase.google.com/docs/reference/rest/auth#section-sign-in-email-password)
- Đặt `RESEND_API_KEY` và `OTP_FROM_EMAIL` bằng khóa gửi email và địa chỉ thuộc miền gửi đã xác minh trên Resend. [Resend Send Email API](https://resend.com/docs/api-reference/emails/send-email)
- Đặt `OTP_SIGNING_SECRET` bằng chuỗi bí mật ngẫu nhiên dài ít nhất 32 ký tự. Lưu biến này và khóa Resend trong môi trường backend.
- Triển khai backend đã cấu hình trước khi phát hành app dùng OTP. Tài khoản đã xác minh vẫn đăng nhập được bằng email và có thể chọn tên đăng nhập trong mục **Tài khoản**.

---

## 2. Build APK cài lên điện thoại Android thật

> **Lưu ý:** Đóng Emulator / Android Studio trước khi build để máy có đủ RAM và không bị đụng Gradle lock.

### A. Build APK dùng ngay (cài trực tiếp lên điện thoại)
```powershell
cd c:\Users\ASUS\Desktop\dev\budget-planner-app
flutter build apk --release --dart-define=API_BASE_URL=https://<domain-cua-ban>.onrender.com/api
```
File APK xuất ra tại:
`budget-planner-app\build\app\outputs\flutter-apk\app-release.apk`

Gửi file này sang điện thoại Android và bấm cài đặt.

### B. Build ký số chính thức (để up Google Play)
1. Tạo keystore 1 lần duy nhất:
   ```powershell
   keytool -genkey -v -keystore c:\Users\ASUS\Desktop\dev\budget-planner-app\upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy `android/key.properties.example` thành `android/key.properties` và điền mật khẩu bạn vừa tạo.
3. Build AAB/APK:
   ```powershell
   flutter build appbundle --release --dart-define=API_BASE_URL=https://<domain-cua-ban>.onrender.com/api
   ```

### C. Cấu hình Google Sign-In cho máy thật
Nếu đăng nhập Google báo lỗi `ApiException: 10`:
1. Lấy `SHA-1` của keystore (`cd android; .\gradlew.bat signingReport`).
2. Vào **Firebase Console → Project Settings → Your Apps (Android) → Add fingerprint** → dán `SHA-1`.
3. Tải lại `google-services.json` mới và thay vào `budget-planner-app/android/app/google-services.json`.
