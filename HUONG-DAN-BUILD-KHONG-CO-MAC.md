# Tạo file IPA all-in-one bằng GitHub Actions — không cần Mac

Bạn chỉ cần máy tính Windows/Mac có trình duyệt và tài khoản GitHub miễn phí. **Không cần dùng Terminal.**

## 1. Giải nén mã nguồn

1. Tải `OfflineMap-source.zip` về máy tính.
2. Windows: bấm chuột phải vào file ZIP > **Giải nén tất cả**.
3. Mac: bấm đúp vào file ZIP.
4. Bạn sẽ thấy thư mục `OfflineMap` chứa `App`, `Tests`, `.github`, `project.yml`…

Source ZIP **không chứa file bản đồ 504 MB**. Workflow sẽ tự tạo bản đồ trên macOS runner.

## 2. Tạo repo GitHub

1. Mở https://github.com và đăng ký/đăng nhập.
2. Bấm nút **+** ở góc trên phải > **New repository**.
3. Repository name: `OfflineMap`.
4. Chọn **Public** (repo công khai thường không tính phút macOS Actions; repo riêng có hạn mức).
5. Không cần chọn **Add README** vì mã nguồn đã có.
6. Bấm **Create repository**.

## 3. Tải mã nguồn lên bằng giao diện web

1. Trong repo mới, bấm **Add file > Upload files**.
2. Mở thư mục `OfflineMap` vừa giải nén.
3. Chọn **tất cả** nội dung bên trong, kể cả thư mục `.github` và `.gitignore`.
   - Windows nếu không thấy file ẩn: File Explorer > **View > Show > Hidden items**.
   - Mac nếu không thấy file ẩn: bấm **Command + Shift + .**
4. Kéo thả vào trang GitHub.
5. Đợi tải xong.
6. Bấm **Commit changes**.

Không cần tải `data-vietnam-z15.pmtiles` lên GitHub.

## 4. Chạy workflow

1. Mở tab **Actions** trong repo.
2. Nếu GitHub yêu cầu kích hoạt workflow, bấm **I understand, enable workflows**.
3. Chọn **Build unsigned IPA** ở cột trái.
4. Bấm **Run workflow**.
5. Chọn branch `main` rồi bấm **Run workflow**.
6. Đợi dấu chuyển sang màu xanh. Lần đầu có thể mất khoảng 15–30 phút do phải tạo bản đồ 504 MB.

Workflow sẽ:

- cài Node/Go/XcodeGen;
- sinh và kiểm tra style offline;
- chạy `tools/prepare-map.sh` để tạo thư mục `App/Resources/Map` và tải/extract `data-vietnam-z15.pmtiles` nếu file chưa có;
- kiểm tra kích thước và SHA-256 của bản đồ;
- tạo Xcode project;
- chạy unit test trên iPhone Simulator;
- build app iOS chưa ký;
- kiểm tra bản đồ nằm trong `.app` và trong IPA;
- đóng `OfflineMap.ipa` all-in-one và tính SHA-256.

## 5. Tải IPA

1. Bấm vào lần chạy có dấu ✅.
2. Cuối trang, mục **Artifacts**, bấm **OfflineMap-unsigned-ipa**.
3. Tải file ZIP về.
4. Giải nén; bên trong có:
   - `OfflineMap.ipa`
   - `SHA256SUMS.txt`
5. Đưa `OfflineMap.ipa` vào AltStore/AltServer để ký và cài.

IPA này **chưa ký**. AltStore sẽ ký bằng Apple ID của bạn. Bản đồ đã nằm sẵn trong IPA; **không cần chép thêm file nào**.

## 6. Nếu workflow bị đỏ

1. Bấm vào lần chạy lỗi.
2. Mở job bị lỗi và dòng chữ đỏ đầu tiên.
3. Chụp màn hình hoặc sao chép log.
4. Gửi kèm báo cáo Kiểm tra từ iPhone cho người làm app.

Lỗi thường gặp:

- Chưa tải đủ thư mục `.github` → workflow không xuất hiện.
- Protomaps đã xoá/đổi build `20261203.pmtiles` → cần cập nhật URL build trong workflow.
- Chạy quá nhiều lần trên repo riêng → hết phút miễn phí; chờ sang tháng sau hoặc dùng repo công khai.
- GitHub đổi phiên bản runner/Xcode → cần cập nhật `macos-26`/Xcode 26.6 trong workflow.

## 7. Cài bản cập nhật, không gỡ app

Khi có bản mới:

1. Trên GitHub, mở `project.yml`.
2. Bấm biểu tượng bút chì.
3. Tăng:
   - `MARKETING_VERSION: "1.0.0"` → ví dụ `"1.0.1"`.
   - `CURRENT_PROJECT_VERSION: "1"` → `"2"`.
4. Commit và chạy lại workflow.
5. Cài đè IPA mới bằng AltStore với **cùng Bundle ID**.

## Giới hạn Apple ID miễn phí

- Tối đa **3 app sideload** đang hoạt động. Bạn đã đủ 3 app nên phải xóa/tắt một app cũ.
- Chứng chỉ hết hạn sau **7 ngày**; ký lại thay vì gỡ.
- Ứng dụng chỉ dùng capability **Background Modes: location**, không cần tài khoản Developer trả phí.
