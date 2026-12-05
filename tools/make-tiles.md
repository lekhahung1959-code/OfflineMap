# Ghi chú tạo dữ liệu PMTiles

Dữ liệu đã dùng: Protomaps build `https://build.protomaps.com/20261203.pmtiles`, tileset 4.15.2.

## Lựa chọn đã thực hiện

- Maxzoom 14: khoảng 275 MB, 83.443 tile entries.
- Maxzoom 15: khoảng 504 MB, 312.351 tile entries.
- Người dùng đã chọn **maxzoom 15**.

## Lệnh đã dùng (môi trường chuẩn bị dữ liệu)

```bash
go-pmtiles extract \
  https://build.protomaps.com/20261203.pmtiles \
  data-vietnam-z15.pmtiles \
  --bbox=102.1,8.4,109.6,23.4 \
  --maxzoom=15
```

Ranh giới hiển thị không dựa vào bbox: app dùng `App/Resources/geo/vietnam.geojson` (Natural Earth 50m) để tạo mặt nạ thế giới-trừ-Việt-Nam và giới hạn camera.

## Kiểm tra

```bash
go-pmtiles verify data-vietnam-z15.pmtiles
go-pmtiles show data-vietnam-z15.pmtiles
sha256sum data-vietnam-z15.pmtiles
```

Kết quả: 503.793.055 byte; SHA-256 `8fc8f685fa199edd5ae31d37c2c4ac954f40d82fec786b1d89ff28140f6be2f2`.

## Lưu ý

- Không commit file PMTiles vào Git.
- Không đặt file PMTiles trong `App/Resources`.
- File dữ liệu phải được chép vào Documents của app sau khi cài.
- Archive hiện chưa có dữ liệu riêng cho Hoàng Sa/Trường Sa.
