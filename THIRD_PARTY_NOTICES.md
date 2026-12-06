# Ghi công và giấy phép

## Dữ liệu bản đồ

- **© OpenStreetMap contributors** — dữ liệu gốc, cấp phép theo **Open Database License (ODbL) 1.0**.
  - Trang giấy phép: https://www.openstreetmap.org/copyright
  - Bản đầy đủ: https://opendatacommons.org/licenses/odbl/1.0/
  - Bản cục bộ: `App/Resources/licenses/OpenStreetMap-ODbL-1.0.txt`
- **Protomaps Basemap 4.15.2** — bộ dựng style/layer và archive PMTiles, giấy phép BSD-3-Clause.
  - https://github.com/protomaps/basemaps
  - Bản cục bộ: `App/Resources/licenses/Protomaps-BSD-3-Clause.txt`
- **Natural Earth 1:50m** — ranh giới Việt Nam dùng cho mặt nạ và kiểm tra tọa độ; public domain.
  - https://www.naturalearthdata.com/
  - Bản cục bộ: `App/Resources/licenses/NaturalEarth-Public-Domain.txt`

Thông báo hiển thị trên bản đồ: **© OpenStreetMap contributors · Protomaps · Natural Earth**.

## Thư viện và tài nguyên

| Thành phần | Phiên bản/nguồn | Giấy phép | Bản cục bộ |
|---|---|---|---|
| MapLibre Native for iOS | 7.1.0, binary XCFramework từ GitHub Releases | BSD-2-Clause | `MapLibre-BSD-2-Clause.txt` |
| PMTiles | đặc tả v3 | BSD-3-Clause | `PMTiles-BSD-3-Clause.txt` |
| Noto Sans | font glyph của Protomaps assets | SIL Open Font License 1.1 | `Noto-Sans-OFL.txt` |
| Tangram Icons | sprite của Protomaps assets | MIT | `Tangrams-Icons-MIT.txt` |
| Protomaps Basemaps | 5.7.2 (công cụ sinh style lúc build) | BSD-3-Clause | `Protomaps-BSD-3-Clause.txt` |

MapLibre Native có các thành phần phụ thuộc riêng. Bản phân phối binary đã chọn từ kênh chính thức; khi phát hành ứng dụng, cần giữ các thông báo giấy phép đi kèm thư viện. Ứng dụng không dùng analytics, crash reporter từ xa, CDN, quảng cáo hay dịch vụ bản đồ trả phí.

## Phạm vi dữ liệu

Archive `data-vietnam-z15.pmtiles` được cắt theo polygon Việt Nam trong `App/Resources/geo/vietnam.geojson` (Natural Earth 50m, 8 polygon), có bbox `102.127441,8.583252,109.444922,23.345215`, không cắt theo bbox hình chữ nhật. Các tile ngoài mặt nạ không hiển thị. Archive hiện **không có dữ liệu riêng cho quần đảo Hoàng Sa và Trường Sa** vì ranh giới/vùng cắt đang dùng không bao gồm các tọa độ đó; đây là giới hạn dữ liệu cần ghi nhận khi kiểm thử.
