# Bản Đồ Offline cho iPhone — All-in-one

Ứng dụng iOS native viết bằng SwiftUI + MapLibre Native, xem bản đồ vector OpenStreetMap/Protomaps **chỉ quanh Việt Nam**, có tòa nhà 3D, GPS theo dõi và nút **Kiểm tra** để tự chẩn đoán trên iPhone.

> **Bản đồ Việt Nam maxzoom 15 được nhúng trực tiếp trong IPA.** Người dùng chỉ cần cài, mở app và dùng; không phải tải, chép hay nhập file PMTiles.

## Trạng thái

- ✅ Mã nguồn và workflow GitHub Actions đã chuyển sang thiết kế **all-in-one**.
- ✅ Workflow tự tạo/xác minh `data-vietnam-z15.pmtiles`, đưa file vào app bundle và kiểm tra SHA-256 sau khi đóng IPA.
- ⚠️ Chưa build được IPA mới trong môi trường hiện tại vì không có macOS/Xcode. Làm theo `HUONG-DAN-BUILD-KHONG-CO-MAC.md` để tạo IPA, rồi kiểm tra theo `BAO-CAO-KIEM-THU.md`.
- ⚠️ Chưa cài/thử bản all-in-one trên iPhone thật.

## Tính năng

- Bản đồ offline Việt Nam **đã nhúng sẵn**, tự chọn khi khởi động; không cần Internet hay thao tác chuẩn bị dữ liệu.
- Style sáng/tối, nhãn tiếng Việt, đường, nước, công viên, tòa nhà 3D.
- Mặt nạ ngoài Việt Nam và giới hạn camera theo bbox Việt Nam.
- GPS thật, follow/course-up, nội suy chuyển động, GPS giả lập.
- Tùy chọn GPS chạy nền, giữ màn hình sáng, chọn kiểu hoạt động.
- Nút **Kiểm tra** với ✅/⚠️/❌/⏭, cách sửa, báo cáo `.txt`, sao chép/chia sẻ và nhật ký xoay vòng.
- Tùy chọn nâng cao: chọn thử archive PMTiles khác trong Cài đặt; bản tích hợp vẫn là lựa chọn mặc định mỗi lần mở app.
- Không gửi vị trí/báo cáo tự động; tọa độ mặc định làm tròn 2 chữ số thập phân.

## Không có

Không có server, web/PWA, tài khoản, API key, quảng cáo, cloud sync, tìm kiếm, chỉ đường từng chặng, ghi hành trình, nhạc hay bản đồ nước ngoài.

## Cấu trúc

- `App/` — mã nguồn ứng dụng.
- `App/Resources/` — style, font, sprite, GeoJSON, biểu tượng, giấy phép; thư mục `Map/` chứa PMTiles do workflow tạo.
- `Tests/` — unit test cho logic và bản đồ tích hợp.
- `tools/` — sinh/kiểm tra style và ghi chú chuẩn bị dữ liệu.
- `project.yml` — cấu hình XcodeGen; đưa PMTiles vào tài nguyên app.
- `.github/workflows/build-ipa.yml` — tạo bản đồ, build/test, đóng IPA all-in-one chưa ký trên macOS.
- `data-vietnam-z15.pmtiles` — dữ liệu lớn; không nằm trong source ZIP/Git, workflow tự tạo hoặc dùng file có sẵn rồi đóng gói vào IPA.

## Bắt đầu nhanh

1. Làm theo `HUONG-DAN-BUILD-KHONG-CO-MAC.md` để tạo IPA all-in-one bằng GitHub Actions.
2. Tải artifact `OfflineMap-unsigned-ipa`, giải nén lấy `OfflineMap.ipa`.
3. Ký/cài bằng AltStore/AltServer rồi mở app. **Không cần chép bản đồ.**
4. Kiểm tra theo `BAO-CAO-KIEM-THU.md`.

## Thông số dữ liệu đã chọn

- Maxzoom **15**.
- Kích thước: **503.793.055 byte** (~504 MB).
- SHA-256: `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`.
- Nguồn: Protomaps build `20261203.pmtiles`, tileset 4.15.2; OSM replication timestamp `2026-12-03T04:00:00Z`.
- PMTiles v3, MVT, gzip, zoom 0–15, 312.351 tile entries.

## Giấy phép

Xem `THIRD_PARTY_NOTICES.md`. Bản giấy phép đầy đủ nằm trong `App/Resources/licenses/` và được đóng gói trong app.
