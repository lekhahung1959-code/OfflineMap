# Báo cáo kiểm thử Bản Đồ Offline — All-in-one

Ngày lập: **05/12/2026** (Asia/Saigon)

## Kết luận hiện tại

- ✅ Đã hoàn thành mã nguồn SwiftUI/MapLibre, tài nguyên cục bộ, 20 unit test và workflow GitHub Actions.
- ✅ Đã chuyển sang thiết kế **all-in-one**: `data-vietnam-z15.pmtiles` là resource của app, tự được chọn khi khởi động.
- ✅ Đã kiểm tra archive PMTiles thật bằng Swift và công cụ `go-pmtiles`.
- ✅ Workflow kiểm tra SHA-256 của bản đồ trong source, `.app` và file IPA.
- ⚠️ **Chưa build được IPA all-in-one mới trong môi trường này** vì không có macOS/Xcode.
- ⚠️ **Chưa cài/thử bản all-in-one trên iPhone thật**. Chưa thể khẳng định app cài được, offline hiển thị đủ, GPS nền hay hiệu năng đạt.
- ⚠️ CI gần nhất đã chạy 20 unit test: **17 đạt, 3 lỗi nil URL** cho archive tích hợp. Bản sửa mới bổ sung tìm archive qua bundle chứa code app, `Bundle(identifier:)`, `Bundle.allBundles`, `resourceURL` và thư mục cha của `.xctest`; đồng thời CI kiểm tra file trong `.app` trước khi chạy test. Cần chạy lại workflow để xác nhận.
- ⚠️ Chưa chạy được `xcodebuild test` trong môi trường Linux; 20 unit test iOS sẽ chạy trong workflow `macos-26 / Xcode 26.6`.

## 1. Kiểm tra đã chạy và đạt

| Hạng mục | Kết quả | Chi tiết |
|---|---|---|
| Style generation | ✅ | `npm run styles` tạo light/dark/placeholder. |
| Style validation | ✅ | `npm run check:styles`: không URL ngoài, source/layer hợp lệ, có 3D/mặt nạ, winding mặt nạ đúng và placeholder không bị lặp scheme `file://`. |
| Swift syntax | ✅ | 36 file `.swift` được parse bằng tree-sitter-swift; không còn lỗi cú pháp mới. Raw string trong `StyleLoader.swift` vẫn là false positive đã biết của parser. Đây chỉ là kiểm tra cú pháp, không thay thế Xcode. |
| Unit test host PMTiles | ✅ | 7/7 test PMTiles chạy bằng Swift/XCTest trên Linux (header, Hilbert, MVT). |
| Unit test host logic | ✅ | 8/8 test logic chạy bằng harness Linux với stub CoreLocation/định dạng; geometry và style dùng tài nguyên thật. |
| Timeout self-test | ✅ | Harness Linux xác nhận bài nhanh thắng, bài chậm bị timeout và nhận cancellation; 2 unit test iOS đã thêm cho CI. |
| Runtime style URL | ✅ | Style light/dark sinh URL riêng theo archive; glyph/sprite bắt đầu bằng `file://`, tile đúng dạng `pmtiles://file:///...`. |
| Bản đồ tích hợp | ⚠️ | `FileLocator` đã tìm archive qua `Bundle.main`, bundle chứa code app, `Bundle(identifier:)`, `Bundle.allBundles`, `resourceURL` và thư mục cha của `.xctest`; ưu tiên archive này trước Documents. Chờ CI xác nhận sau sửa. |
| Unit test bundle | ⚠️ | Đã thêm test kiểm tra resource tồn tại, đúng 503.793.055 byte, header zoom 0–15 và được chọn đầu tiên; CI mới kiểm tra trước file trong `.app` rồi mới chạy test. Chờ chạy lại. |
| Tái lập dữ liệu | ✅ | `go-pmtiles v1.31.2 extract --region=App/Resources/geo/vietnam.geojson --maxzoom=15` tạo lại đúng 503.793.055 byte và SHA-256 `8fc8f6…f6be2f2`; `verify` đạt. |
| PMTiles header | ✅ | Magic/version/offset/toàn vẹn hợp lệ; 503.793.055 byte; center 105.7861815, 15.9642335. |
| PMTiles structure | ✅ | `go-pmtiles verify` hoàn tất. |
| Hilbert TileID | ✅ | Khớp các mẫu đặc tả, gồm `z12/x3423/y1763 = 19.078.479`. |
| Đọc tile thật | ✅ | Đọc/giải nén 6 tile mẫu Hà Nội và Hải Phòng ở z10, z14, z15. |
| Schema tile | ✅ | Có `boundaries`, `buildings`, `earth`, `landuse`, `places`, `pois`, `roads`, `water`. |
| Metadata | ✅ | 9 vector layers; OSM replication `2026-12-03T04:00:00Z`; tileset 4.15.2. |
| Style snapshot | ✅ | Light/dark đều có 3 source, 74 layer, `buildings-3d`, `outside-vietnam-mask`, không URL http/https. |
| Ranh giới Việt Nam | ✅ | Hà Nội/Hải Phòng trong polygon; Vientiane ngoài polygon; 8 polygons. |
| Nội suy GPS | ✅ | Midpoint giữa 2 fix đúng; course quay qua 350°→10° không nhảy sai. |
| Camera policy | ✅ | Zoom đứng yên 17.4, giảm dần theo tốc độ; không xoay khi <1 m/s. |
| Localizable.strings | ✅ | Mọi khóa gọi tĩnh trong Swift đều có; nội dung không yêu cầu chép bản đồ. |
| Tài nguyên đã tối giản | ✅ | 15 file glyph (3 fontstack × 5 dải tiếng Việt) và 8 file sprite light/dark (@1x, @2x). |

### Tile mẫu đã đọc

| Khu vực | Zoom | Tile X/Y | Byte nén | Byte giải nén |
|---|---:|---:|---:|---:|
| Hà Nội | 10 | 813/450 | 108.382 | 147.372 |
| Hà Nội | 14 | 13009/7212 | 77.176 | 122.723 |
| Hà Nội | 15 | 26019/14425 | 81.841 | 167.741 |
| Hải Phòng | 10 | 815/451 | 45.590 | 61.128 |
| Hải Phòng | 14 | 13047/7221 | 33.279 | 51.960 |
| Hải Phòng | 15 | 26094/14443 | 10.430 | 16.292 |

## 2. Thông tin dữ liệu

- File: `data-vietnam-z15.pmtiles`
- Kích thước: **503.793.055 byte** (~504 MB).
- SHA-256: `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`
- Nguồn: Protomaps build `20261203.pmtiles`, tileset **4.15.2**.
- PMTiles v3, MVT, gzip, clustered, zoom **0–15**.
- 329.570 addressed tiles; 312.351 tile entries; 295.970 tile contents.
- Bbox: `102.127441,8.583252` → `109.444922,23.345215`.
- Ranh giới: Natural Earth 50m, feature Việt Nam, 8 polygons.
- **Giới hạn:** chưa có dữ liệu riêng cho Hoàng Sa/Trường Sa.

## 3. Kiểm tra bắt buộc trên iPhone — CHƯA THỰC HIỆN

Sau khi build và cài IPA all-in-one, thực hiện theo thứ tự:

### Cài đặt và dữ liệu tích hợp

- [ ] AltStore ký và cài thành công trên iPhone XS/XR iOS 18.
- [ ] Mở app không crash.
- [ ] Xóa/tắt 1 app sideload cũ để còn slot.
- [ ] Mở app lần đầu; bản đồ tự hiển thị, không có màn hình yêu cầu chép file.
- [ ] **Kiểm tra > Chạy tất cả**: nhóm Dữ liệu bản đồ thấy ✅.
- [ ] File `data-vietnam-z15.pmtiles` có trong IPA và khớp SHA-256.
- [ ] Ký/cài đè bản mới cùng Bundle ID; bản đồ vẫn dùng được.
- [ ] IPA sai/thiếu resource: app không crash, hiển thị cách sửa.

### Offline và bản đồ

- [ ] Bật máy bay + tắt Wi-Fi ngay từ lần mở đầu; bản đồ vẫn hiển thị.
- [ ] Zoom toàn quốc → Hà Nội/Hải Phòng → tòa nhà.
- [ ] Tòa nhà 3D có khối, camera nghiêng.
- [ ] Đường, nước, công viên, ranh giới tỉnh hiển thị.
- [ ] Nhãn `Nguyễn Trãi`, `Đường Láng`, `Phố Huế` đủ dấu.
- [ ] Kéo ra ngoài Việt Nam bị chặn/che.
- [ ] Đổi sáng/tối đúng.
- [ ] Nút Kiểm tra chạy khi có mạng và khi offline.

### GPS

- [ ] Từ chối quyền: bài GPS hiện ❌ + cách sửa, bản đồ vẫn xem được.
- [ ] Cho phép Khi dùng ứng dụng: có fix, sai số/tốc độ/hướng/độ cao/tuổi fix.
- [ ] Vị trí gần đúng: app hướng dẫn xin chính xác.
- [ ] GPS thật 30 phút: kim mượt, không giật, RAM ổn định.
- [ ] GPS giả lập 20 giây: chấm di chuyển, camera follow/course-up.
- [ ] Khóa màn hình/chuyển app 10 phút: GPS nền vẫn nhận fix.
- [ ] Pin hao hợp lý; app không bị iOS kill.

### Hiệu năng và báo cáo

- [ ] FPS trung bình ≥45 hoặc ghi nhận cảnh báo <30.
- [ ] `phys_footprint` không tăng bất thường.
- [ ] Ghi/đọc file thử trong Documents và xóa đúng file thử.
- [ ] Giữ màn hình sáng đúng khi bật/tắt chế độ đi đường.
- [ ] Sao chép báo cáo dán ra đầy đủ.
- [ ] Chia sẻ báo cáo `.txt` thành công.
- [ ] Báo cáo mặc định làm tròn tọa độ; bật công tắc mới hiện chính xác.
- [ ] Nhật ký xoay vòng và xem được trong Cài đặt.

## 4. Cách ghi kết quả

Trên iPhone, mở **Kiểm tra > Chạy tất cả**, rồi bấm **Chia sẻ báo cáo (.txt)**. Lưu báo cáo này và cập nhật checklist ở trên. Không gửi vị trí chính xác nếu không cần thiết.
