# Hướng dẫn dùng Bản Đồ Offline

## Trước khi cài

- Bạn đang có **3 app sideload** với Apple ID miễn phí. Muốn cài app này, hãy **xóa/tắt một app sideload cũ** để trống 1 chỗ.
- Chứng chỉ Apple ID miễn phí hết hạn sau **7 ngày**. Khi hết hạn, hãy **ký/cài đè lại**, không cần gỡ app.
- iPhone cần khoảng **1 GB trống** để cài bản all-in-one chứa bản đồ ~504 MB.
- Bundle ID mặc định: `com.namson.offlinemap`. Nếu công cụ sideload đổi Bundle ID, hãy dùng cùng Bundle ID khi cài lại.

## 1. Cài ứng dụng

1. Mở AltStore/AltServer trên máy tính.
2. Chọn file `OfflineMap.ipa` bản all-in-one chưa ký.
3. Đăng nhập Apple ID miễn phí khi công cụ yêu cầu.
4. Chọn iPhone của bạn rồi bấm **Install**.
5. Trên iPhone, mở **Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị**, tin cậy nhà phát triển nếu iPhone yêu cầu.
6. Mở **Bản Đồ Offline**.

Nếu AltStore báo đủ 3 app, hãy gỡ/tắt một app sideload cũ rồi thử lại.

## 2. Bản đồ đã có sẵn

**Không cần chép file, không cần Google Drive, không cần mở app Tệp.** Bản đồ Việt Nam maxzoom 15 nằm trong IPA và tự được chọn khi app khởi động.

Nếu app hiển thị màn hình “Không tìm thấy bản đồ tích hợp”, hãy cài lại `OfflineMap.ipa` mới nhất rồi mở **Kiểm tra > Chạy tất cả**.

## 3. Dùng bản đồ

- **Phóng to/Thu nhỏ:** nút `+` và `−`.
- **Định tâm lại:** nút hình châm ở dưới.
- **Bản đồ 2D/3D, Hướng Bắc:** nút la bàn ở cạnh phải. Bấm để chuyển 2D hướng Bắc ↔ 3D theo hướng đi.
- **Tòa nhà 3D:** nút hình tòa nhà.
- **Sáng/Tối:** nút mặt trời/mặt trăng.
- **GPS:** nút hình tam giác ▶ màu xanh ở dưới để bắt đầu; chọn **Cho phép khi dùng ứng dụng** hoặc **Luôn luôn**.
- **GPS giả lập:** nút tia sáng, dùng để thử camera mà không cần đi thật.

Kéo bản đồ bằng tay sẽ tạm dừng theo dõi. App tự định tâm lại sau 8 giây nếu bật tùy chọn đó trong Cài đặt.

## 4. Thử offline thật

1. Mở Bản Đồ Offline và chờ bản đồ hiển thị.
2. Bật **Chế độ máy bay**.
3. Tắt Wi‑Fi.
4. Mở lại Bản Đồ Offline, zoom từ toàn quốc xuống Hà Nội/Hải Phòng.
5. Mở **Kiểm tra > Chạy tất cả**.

Nếu vẫn có mạng, bài kiểm tra sẽ hiện ⚠️ nhắc bạn bật máy bay.

## 5. GPS chạy nền

1. Mở **Cài đặt** của app.
2. Bật **GPS chạy nền**.
3. Bấm **Xin quyền Luôn luôn** rồi chọn **Luôn luôn**.
4. Bật **Vị trí chính xác** trong Cài đặt iPhone nếu được hỏi.
5. Bấm nút GPS trên bản đồ.
6. Khóa màn hình hoặc mở app khác để thử.

GPS nền có thể làm nhanh hết pin. iOS có thể hạn chế ứng dụng nếu pin yếu, máy nóng hoặc người dùng tắt quyền nền.

## 6. Gửi báo cáo lỗi

1. Mở **Kiểm tra**.
2. Bấm **Chạy tất cả**.
3. Bấm **Sao chép báo cáo** hoặc **Chia sẻ báo cáo (.txt)**.
4. Gửi cho người làm app.

Báo cáo mặc định chỉ làm tròn tọa độ còn 2 chữ số thập phân. Chỉ bật **Gồm tọa độ chính xác** nếu bạn thật sự muốn chia sẻ vị trí chính xác. App không tự gửi báo cáo.

## 7. Khi hết hạn 7 ngày

1. Mở lại AltStore/AltServer.
2. Chọn **Bản Đồ Offline**.
3. Ký/cài đè lại với cùng Apple ID và cùng Bundle ID.
4. Mở app; bản đồ vẫn nằm trong IPA.

## Tùy chọn nâng cao

Trong **Cài đặt > Dữ liệu bản đồ**, bạn có thể chọn thử một archive `.pmtiles` khác. Đây không phải bước bắt buộc; mỗi lần mở app, bản đồ Việt Nam tích hợp được ưu tiên.

## Lưu ý

- App chỉ hỗ trợ xem bản đồ và GPS; không chỉ đường từng chặng, không tìm kiếm địa điểm.
- Dữ liệu hiện chưa có phần riêng cho Hoàng Sa/Trường Sa.
- Nếu app bị đóng khi ở nền, hãy kiểm tra quyền **Luôn luôn**, dung lượng pin và cài đặt hạn chế nền của iOS.
