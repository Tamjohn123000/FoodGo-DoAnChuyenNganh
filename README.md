# FoodGo — Ứng dụng Đặt và Giao Đồ Ăn

## Thông tin đồ án
- **Đề tài:** Xây dựng ứng dụng đặt và giao đồ ăn FoodGo
- **Sinh viên thực hiện:** Lê Huỳnh Hiếu Tâm (MSSV: 110123174)
- **Kiến trúc hệ thống:** 4 vai trò (Khách hàng, Chủ quán, Shipper, Quản trị viên)

## Công nghệ & Công cụ phát triển
- **Mobile App:** Flutter / Dart — phát triển và biên dịch trên **Android Studio**
- **Backend API:** ASP.NET Core (.NET 9 Web API), Entity Framework Core — phát triển trên **Visual Studio 2022**
- **Cơ sở dữ liệu:** Microsoft SQL Server (32 bảng chuẩn 3NF) — quản trị bằng **SQL Server Management Studio (SSMS)**
- **Triển khai API:** SmarterASP.NET (HTTPS)

## Cấu trúc thư mục
- `source-code/backend/`: Mã nguồn Backend API (`DatDoAnAPI.sln`, `DatDoAnAPI/`)
- `source-code/mobile/`: Mã nguồn ứng dụng di động Flutter (`dat_do_an_flutter/`)
- `database/`: Kịch bản khởi tạo cấu trúc và dữ liệu mẫu SQL Server (`FoodGo_Database.sql`)
- `san-pham/`: Tệp cài đặt Android `.apk` (hoặc tải trực tiếp tại mục **Releases**)
- `tai-lieu/`:
  - Báo cáo đồ án (Word & PDF)
  - Slide thuyết trình bảo vệ (PowerPoint)
  - Poster đồ án
  - Đề cương chi tiết

## Hướng dẫn cài đặt và chạy dự án

### 1. Khởi tạo Cơ sở dữ liệu (SQL Server / SSMS)
1. Mở **SQL Server Management Studio (SSMS)** và tạo một cơ sở dữ liệu trống (ví dụ: `FoodGo`).
2. Mở tệp `database/FoodGo_Database.sql` trên cơ sở dữ liệu vừa tạo và nhấn **Execute (F5)** để khởi tạo đủ 32 bảng cùng dữ liệu mẫu.

### 2. Chạy Backend API (Visual Studio 2022)
1. Mở tệp `source-code/backend/DatDoAnAPI.sln` bằng **Visual Studio 2022**.
2. Cập nhật chuỗi kết nối `DefaultConnection` và cấu hình JWT trong `DatDoAnAPI/appsettings.json`.
3. Nhấn **F5** (hoặc chạy `dotnet run` trong thư mục `DatDoAnAPI`) để khởi chạy API.

### 3. Chạy ứng dụng Mobile (Android Studio)
1. Mở **Android Studio** (đã cài sẵn **Flutter SDK** và plugin **Flutter / Dart**).
2. Chọn **File -> Open** và trỏ tới thư mục `source-code/mobile/dat_do_an_flutter`.
3. Mở tệp `pubspec.yaml` và bấm **Pub get** (hoặc chạy `flutter pub get` trong Terminal của Android Studio).
4. Kiểm tra đường dẫn `baseUrl` trỏ về API đang chạy (SmarterASP.NET hoặc máy chủ cục bộ).
5. Chọn thiết bị Android thật hoặc máy ảo (Android Emulator) trên thanh công cụ rồi bấm **Run (Shift + F10)**.

## Ghi chú dữ liệu
- Các tệp tài liệu trong thư mục `tai-lieu/` là phiên bản chính thức đã nộp.
- Dữ liệu trên CSDL trực tuyến và tệp script `database/FoodGo_Database.sql` đã được bổ sung thêm cửa hàng và món ăn mới phục vụ demo thực tế (4 cửa hàng, 11 món ăn).
