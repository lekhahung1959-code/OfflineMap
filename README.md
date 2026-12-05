# Bản Đồ Offline cho iPhone và android

Ứng dụng iOS native viết bằng SwiftUI + MapLibre Native, xem bản đồ vector OpenStreetMap/Protomaps **chỉ quanh Việt Nam**, có tòa nhà 3D, GPS theo dõi và nút **Kiểm tra** để tự chẩn đoán trên iPhone.

> Trạng thái: mã nguồn và quy trình GitHub Actions đã chuẩn bị. **Chưa build IPA và chưa kiểm thử trên iPhone thật** vì môi trường hiện tại không có macOS/Xcode. Làm theo `HUONG-DAN-BUILD-KHONG-CO-MAC.md` để tạo IPA, rồi làm các bài kiểm tra trong `BAO-CAO-KIEM-THU.md`.

## Tính năng

- Bản đồ offline từ file PMTiles cục bộ; không cần Internet khi đã chép dữ liệu.
- Style sáng/tối, nhãn tiếng Việt, đường, nước, công viên, tòa nhà 3D.
- Mặt nạ ngoài Việt Nam và giới hạn camera theo bbox Việt Nam.
- GPS thật, follow/course-up, nội suy chuyển động, GPS giả lập để thử không cần ra đường.
- Tùy chọn GPS chạy nền, giữ màn hình sáng, chọn kiểu hoạt động.
- Tự quét `.pmtiles` trong Documents; chọn file ngoài bằng Document Picker.
- Nút **Kiểm tra** với ✅/⚠️/❌/⏭, cách sửa, báo cáo `.txt`, sao chép/chia sẻ và nhật ký xoay vòng.
- Không gửi vị trí/báo cáo tự động; tọa độ mặc định làm tròn 2 chữ số thập phân.

## Không có

Không có server, web/PWA, tài khoản, API key, quảng cáo, cloud sync, tìm kiếm, chỉ đường từng chặng, ghi hành trình, nhạc hay bản đồ nước ngoài.

## Cấu trúc

- `App/` — mã nguồn ứng dụng.
- `App/Resources/` — style, font, sprite, GeoJSON, biểu tượng, giấy phép.
- `Tests/` — unit test cho logic thuần.
- `tools/` — sinh/kiểm tra style và ghi chú chuẩn bị dữ liệu.
- `project.yml` — cấu hình XcodeGen.
- `.github/workflows/build-ipa.yml` — build/test/đóng IPA chưa ký trên macOS.
- `data-vietnam-z15.pmtiles` — dữ liệu lớn, **không nằm trong IPA và không nằm trong source ZIP**.

## Bắt đầu nhanh

1. Đọc `HUONG-DAN-CHEP-BAN-DO.md` để chép file bản đồ vào iPhone.
2. Đọc `HUONG-DAN-BUILD-KHONG-CO-MAC.md` để tạo IPA bằng GitHub Actions.
3. Cài IPA bằng AltStore/AltServer rồi kiểm tra theo `BAO-CAO-KIEM-THU.md`.

## Thông số dữ liệu đã chọn

- Maxzoom **15** (người dùng đã chọn sau khi so sánh khoảng 504 MB với 275 MB của maxzoom 14).
- Kích thước: **503.793.055 byte**.
- SHA-256: `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`.
- Nguồn: Protomaps build `20261203.pmtiles`, tileset 4.15.2; OSM replication timestamp `2026-12-03T04:00:00Z`.
- PMTiles v3, MVT, gzip, zoom 0–15, 312.351 tile entries.

## Giấy phép

Xem `THIRD_PARTY_NOTICES.md`. Bản giấy phép đầy đủ nằm trong `App/Resources/licenses/` và được đóng gói trong app.
