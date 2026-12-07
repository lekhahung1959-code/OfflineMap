# Bản Đồ Offline cho iPhone & Android — All-in-one

Ứng dụng bản đồ native cho **iPhone và Android**, dùng dữ liệu vector OpenStreetMap/Protomaps chỉ quanh Việt Nam, có tòa nhà 3D, GPS theo dõi và nút **Kiểm tra** để tự chẩn đoán ngay trên thiết bị.

> **Bản đồ Việt Nam maxzoom 15 đã được nhúng sẵn trong APK và IPA.** Người dùng chỉ cần tải, cài, mở app và dùng; không phải tải thêm, chép hay nhúng file PMTiles.

## Tải bản phát hành

| Nền tảng | Tệp cài đặt | Dung lượng | SHA-256 |
|---|---|---:|---|
| **Android 6.0+** | [OfflineMap.apk](https://github.com/lekhahung1959-code/OfflineMap/releases/download/app/OfflineMap.apk) | 561.460.026 byte (~561 MB) | `0c999b50e1a38f4a0af5a1f2b57cf8ed8471959b788e41c81065893c20f7b2fb` |
| **iPhone/iPad iOS 15.5+** | [OfflineMap.ipa](https://github.com/lekhahung1959-code/OfflineMap/releases/download/app/OfflineMap.ipa) | 516.090.322 byte (~516 MB) | `6c9bbb5773908214a15d9f2d83ed38024932b6a6ab561757b78d96f88e64401d` |

Xem tất cả các bản phát hành tại: **[GitHub Releases](https://github.com/lekhahung1959-code/OfflineMap/releases)**

### Lưu ý khi cài

- **Android:** mở file APK đã tải và cho phép cài đặt từ nguồn không rõ nếu thiết bị yêu cầu.
- **iOS:** file IPA là bản chưa ký chứng chỉ phân phối. Cần ký và cài bằng **AltStore/AltServer** hoặc công cụ ký tương đương.
- File cài có dung lượng khoảng **0,5 GB** vì đã chứa toàn bộ bản đồ Việt Nam maxzoom 15.
- Sau khi cài, mở app là bản đồ tự hiển thị. **Không cần chép `data-vietnam-z15.pmtiles` vào Documents/Files.**

## Trạng thái

- ✅ Đã có **APK Android all-in-one** để tải và cài trực tiếp.
- ✅ Đã có **IPA iOS all-in-one** để ký và cài bằng AltStore/AltServer.
- ✅ Bản đồ Việt Nam maxzoom 15 được nhúng sẵn trong cả APK và IPA.
- ✅ Ứng dụng tự chọn archive tích hợp khi khởi động; không cần thao tác chuẩn bị dữ liệu.
- ✅ Mã nguồn iOS và workflow GitHub Actions để build lại bản chưa ký.
- ✅ Workflow kiểm tra SHA-256 của bản đồ trong source, app bundle và IPA.

## Tính năng

- Bản đồ offline Việt Nam **nhúng sẵn**, dùng được khi không có Internet.
- Style sáng/tối, nhãn tiếng Việt, đường, nước, công viên, tòa nhà 3D.
- Mặt nạ ngoài Việt Nam và giới hạn camera theo ranh giới Việt Nam.
- GPS thật, follow/course-up, nội suy chuyển động và GPS giả lập.
- Tùy chọn GPS chạy nền, giữ màn hình sáng, chọn kiểu hoạt động.
- Nút **Kiểm tra** với trạng thái ✅/⚠️/❌/⏭, cách sửa, báo cáo `.txt`, sao chép/chia sẻ và nhật ký xoay vòng.
- Tùy chọn nâng cao: chọn thử archive PMTiles khác; bản tích hợp vẫn là lựa chọn mặc định mỗi lần mở app.
- Không gửi vị trí/báo cáo tự động; tọa độ mặc định làm tròn 2 chữ số thập phân.

## Không có

Không có server, web/PWA, tài khoản, API key, quảng cáo, cloud sync, tìm kiếm, chỉ đường từng chặng, ghi hành trình, nhạc hay bản đồ nước ngoài.

## Cấu trúc mã nguồn

- `App/` — mã nguồn ứng dụng iOS.
- `App/Resources/` — style, font, sprite, GeoJSON, biểu tượng, giấy phép; thư mục `Map/` chứa PMTiles do workflow tạo.
- `Tests/` — unit test cho logic và bản đồ tích hợp.
- `tools/` — sinh/kiểm tra style và ghi chú chuẩn bị dữ liệu.
- `project.yml` — cấu hình XcodeGen; đưa PMTiles vào tài nguyên app.
- `.github/workflows/build-ipa.yml` — tạo bản đồ, build/test, đóng IPA all-in-one chưa ký trên macOS.
- `data-vietnam-z15.pmtiles` — dữ liệu lớn; không nằm trong source ZIP/Git, workflow tự tạo hoặc dùng file có sẵn rồi đóng gói vào IPA.

## Build lại bản iOS

1. Làm theo [HUONG-DAN-BUILD-KHONG-CO-MAC.md](HUONG-DAN-BUILD-KHONG-CO-MAC.md) để tạo IPA all-in-one bằng GitHub Actions.
2. Tải artifact `OfflineMap-unsigned-ipa`, giải nén lấy `OfflineMap.ipa`.
3. Ký/cài bằng AltStore/AltServer rồi mở app. **Không cần chép bản đồ.**
4. Kiểm tra theo [BAO-CAO-KIEM-THU.md](BAO-CAO-KIEM-THU.md).

## Thông số dữ liệu bản đồ

- Maxzoom: **15**.
- Kích thước archive: **503.793.055 byte** (~504 MB).
- SHA-256 archive: `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`.
- Nguồn: Protomaps build `20261203.pmtiles`, tileset 4.15.2.
- PMTiles v3, MVT, gzip, zoom 0–15, **312.351 tile entries**.
- Vùng dữ liệu: polygon Việt Nam, Natural Earth 50m, 8 polygon.

## Tài liệu

- [Hướng dẫn sử dụng](HUONG-DAN-NGUOI-DUNG.md)
- [Hướng dẫn build IPA không có Mac](HUONG-DAN-BUILD-KHONG-CO-MAC.md)
- [Báo cáo kiểm thử](BAO-CAO-KIEM-THU.md)
- [Giấy phép và nguồn dữ liệu](THIRD_PARTY_NOTICES.md)

## Giấy phép

Xem [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Bản giấy phép đầy đủ nằm trong `App/Resources/licenses/` và được đóng gói trong app.
