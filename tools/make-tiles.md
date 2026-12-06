# Ghi chú tạo dữ liệu PMTiles

Dữ liệu đã dùng: Protomaps build `https://build.protomaps.com/20261203.pmtiles`, tileset 4.15.2.

## Lựa chọn đã thực hiện

- Maxzoom 14: khoảng 275 MB, 83.443 tile entries.
- Maxzoom 15: khoảng 504 MB, 312.351 tile entries.
- Người dùng đã chọn **maxzoom 15**.

## Lệnh đã dùng / workflow dùng

```bash
/bin/bash tools/prepare-map.sh
```

Script tải binary `go-pmtiles` phù hợp với kiến trúc macOS, kiểm tra SHA-256 của binary, extract bản đồ và kiểm tra SHA-256 của archive. Lệnh extract tương đương:

```bash
go-pmtiles extract \
  https://build.protomaps.com/20261203.pmtiles \
  App/Resources/Map/data-vietnam-z15.pmtiles \
  --region=App/Resources/geo/vietnam.geojson \
  --maxzoom=15
```

Archive được cắt theo **polygon Việt Nam** trong `App/Resources/geo/vietnam.geojson` (Natural Earth 50m, 8 polygon), không cắt theo bbox hình chữ nhật. Bbox của archive là `102.127441, 8.583252, 109.444922, 23.345215`. App cũng dùng chính GeoJSON này để tạo mặt nạ thế giới-trừ-Việt-Nam và giới hạn camera.

## Kiểm tra

```bash
go run github.com/protomaps/go-pmtiles@v1.31.2 verify App/Resources/Map/data-vietnam-z15.pmtiles
go run github.com/protomaps/go-pmtiles@v1.31.2 show App/Resources/Map/data-vietnam-z15.pmtiles
shasum -a 256 App/Resources/Map/data-vietnam-z15.pmtiles
```

Kết quả: 503.793.055 byte; SHA-256 `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`.

## Đóng gói all-in-one

- File PMTiles được giữ ngoài Git/source ZIP để tránh repository 504 MB.
- `.github/workflows/build-ipa.yml` gọi `tools/prepare-map.sh` để tạo file trong `App/Resources/Map` nếu chưa có và xác minh SHA-256.
- `project.yml` cũng có pre-build script gọi cùng `tools/prepare-map.sh`, nên build vẫn tự chuẩn bị bản đồ ngay cả khi workflow cũ không có bước tạo map.
- `project.yml` đưa cả thư mục `Map` vào app bundle dưới dạng folder reference.
- Sau khi build, workflow kiểm tra lại SHA-256 của file trong `.app` và bên trong `OfflineMap.ipa`.
- Người dùng không phải chép file vào Documents/Files/Google Drive.
- Archive hiện chưa có dữ liệu riêng cho Hoàng Sa/Trường Sa.
