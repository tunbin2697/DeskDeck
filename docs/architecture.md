# DeskDeck Architecture & Usage Guide

DeskDeck là hệ thống điều khiển máy tính Windows từ xa qua mạng LAN (nút bấm mở app, tăng/giảm âm lượng, điều khiển media) kết hợp chế độ khung ảnh trình chiếu (Slideshow), được thiết kế **100% Portable** trong thư mục dự án và **tối ưu hiệu năng cho Android cấu hình thấp (Realme C12)**.

---

## 1. Môi trường Portable (`.tools/`)
Toàn bộ SDK và cache đều nằm gọn trong `DeskDeck/.tools/`:
- `.tools/uv-python/` & `.tools/venv/`: Python 3.12 và thư viện Host (`aiohttp`, `Pillow`, `pycaw`, `comtypes`).
- `.tools/jdk/`: OpenJDK 21 LTS.
- `.tools/android-sdk/`: `platform-tools` (`adb`), `platforms;android-35`, `build-tools;35.0.0` (không cài emulator).
- `.tools/flutter/`: Flutter SDK stable.
- `.tools/pub-cache/`, `.tools/gradle-home/`, `.tools/android-user-home/`: Toàn bộ cache build.

Khi không dùng nữa, chỉ cần tắt Host và xóa thư mục `DeskDeck` là sạch hoàn toàn khỏi máy.

---

## 2. Chạy Windows Host & Tùy chỉnh cấu hình

### Khởi động Host
```powershell
.\scripts\run-host.ps1
```
Host sẽ tự sinh cấu hình `host/config.json` (từ `host/config.example.json`) và mã ghép đôi trong `host/.pairing.json`, sau đó in ra **LAN IP**, **Port (8765)** và **Mã PIN 6 số**.

> **Lưu ý Firewall:** Lần đầu chạy, nếu Windows Firewall hỏi quyền truy cập mạng cho Python, hãy cho phép trên mạng **Private**.

### Thêm app hoặc đổi thư mục ảnh trình chiếu
Mở `host/config.json` và chỉnh sửa:
- `slideshow.photosDir`: Đường dẫn thư mục chứa ảnh trên Windows (ví dụ `"D:\\Photos\\Wallpapers"`).
- `buttons`: Thêm hoặc sửa các nút bấm:
  - `action`: `launch_app`, `volume_up`, `volume_down`, `volume_set`, `volume_mute`, `media_play_pause`, `media_next`, `media_prev`.
  - `target`: Đường dẫn `.exe` hoặc URL `https://...` (chỉ áp dụng cho `launch_app`).

---

## 3. Build & Cài đặt APK lên Realme C12

1. Build bản Release tách theo kiến trúc CPU (`--split-per-abi`):
   ```powershell
   .\scripts\build-apk.ps1
   ```
2. Bật **USB Debugging** trên Realme C12, cắm cáp USB và chạy:
   ```powershell
   .\scripts\install-apk.ps1
   ```
   Script tự động kiểm tra ABI của máy (`armeabi-v7a` hoặc `arm64-v8a`) và cài đúng file APK nhẹ nhất.

---

## 4. Kiến trúc & Giao thức API

```
[Flutter Client (Realme C12)]
   ├── UDP Broadcast (53841) ───────► [lan_discovery.py] (Tìm Host trong LAN)
   ├── HTTP REST (8765)      ───────► [http_ws_server.py]
   │     ├── GET  /api/v1/health
   │     ├── POST /api/v1/pair (PIN -> Bearer Token)
   │     ├── GET  /api/v1/deck
   │     └── GET  /api/v1/images/{id}?w=720 (WebP resized + ETag)
   └── WebSocket /ws         ───────► [DeckService] ──► [WindowsActionExecutor]
```

### Bảo mật mạng LAN
- **Pairing PIN & Bearer Token**: Mọi API lấy dữ liệu, ảnh và WebSocket đều bắt buộc xác thực Bearer Token (`hmac.compare_digest`). Endpoint `/pair` giới hạn tối đa 10 lần nhập sai mỗi 15 phút theo IP.
- **Allowlist nút bấm**: Mobile chỉ gửi `buttonId` (vd `"vol_up"`). Host tra cứu trong `host/config.json` cục bộ, không bao giờ nhận đường dẫn hay lệnh shell từ mạng.
- **Chống Path Traversal**: Ảnh được ánh xạ qua `id` (12 ký tự SHA-256), giới hạn độ phân giải `[240..1280]` và kiểm tra `is_relative_to(photos_dir)`.

---

## 5. Giao diện v2: Màn hình ngang, Fullscreen & Tương tác thông minh
- **Màn hình ngang (Landscape-First) & Always Fullscreen**: Khóa xoay ngang mặc định và bật `immersiveSticky` xuyên suốt. Kéo từ mép trên xuống để mở **Pull-Down Header** (chuyển trang nhanh, mở trình sửa nút, đồng bộ Host, cài đặt cảm biến/độ sáng, ngắt kết nối).
- **Điều hướng vuốt 3 trang**:
  - Vuốt trái (`0`): **Slideshow** ảnh từ Host.
  - Trang chính mặc định (`1`): **Deck** điều khiển nút bấm & thanh trượt tùy biến (`Âm lượng tổng` | `App Mixer` từng ứng dụng | `Độ sáng màn hình PC` qua DDC/CI giống Twinkle Tray).
  - Vuốt phải (`2`): **Đồng hồ & Trang trí (Standby)** với nền Bing Photo mỗi ngày, hiệu ứng hạt nhẹ 20fps, thú cưng **Mochi** phản ứng theo ngữ cảnh PC (`focus`/`music`), Thời tiết Open-Meteo, Pomodoro Mini và Quote.
- **Cảm biến tiệm cận & Độ sáng tự động (`MainActivity.kt`)**:
  - Vẫy tay gần cảm biến tiệm cận (IR) khi đang ở trang Đồng hồ để đánh thức về trang Deck (không dùng camera).
  - Tự động giảm độ sáng cửa sổ khi sang trang Đồng hồ và tăng lại khi dùng Deck (`WindowManager.LayoutParams.screenBrightness`).
- **Tùy biến nút Deck & Stickers (`ButtonEditorSheet`)**:
  - Cho phép thêm/sửa/xóa nút trực tiếp trên điện thoại, chọn hành động từ `GET /api/v1/catalog` (`open_url` nhập URL web, `launch_app`, khóa máy, chụp màn hình...), đổi màu sắc và chọn icon từ Material, **129 WebP stickers** tích hợp từ `DailyOverlay` (`host/assets/icons/`), hoặc URL ảnh mạng; lưu thẳng vào `host/config.json`.

---

## 6. Tối ưu chuyên biệt cho Realme C12 (Helio G35, 3GB RAM)
- **Resize ảnh phía Host**: Ảnh gốc được resize bằng Pillow xuống `720px` WebP (~40–80KB) và cache đĩa, giúp Realme C12 giải mã cực nhanh và tốn ~3MB RAM thay vì ~48MB/ảnh.
- **Giới hạn `imageCache`**: `PaintingBinding.instance.imageCache` được khóa tối đa `20 ảnh / 32MB RAM`. Slideshow chỉ `precacheImage` trước đúng 1 ảnh kế tiếp.
- **Giao diện không gây nghẽn GPU/CPU**: Loại bỏ `BackdropFilter` (blur) và `BoxShadow` đa lớp; dùng bề mặt phẳng phân tầng, viền `1px`, `RepaintBoundary` cho từng ô nút, và `ValueNotifier` cô lập từng vùng UI.
- **Ít dependency tối đa**: Client dùng `dart:io` thuần cho HTTP/WebSocket/UDP và `MethodChannel` thuần cho giữ sáng màn hình, giúp APK nhỏ gọn và khởi động nhanh.
