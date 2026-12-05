# Ghi chú tài nguyên cục bộ

## Font glyph

Nguồn: https://github.com/protomaps/basemaps-assets

Đã đóng gói các dải cần cho tiếng Việt:

- `0-255`
- `256-511`
- `768-1023`
- `7680-7935`
- `8192-8447`

Ba fontstack:

- Noto Sans Regular
- Noto Sans Medium
- Noto Sans Italic

Thư mục: `App/Resources/fonts/<fontstack>/<range>.pbf`. Chỉ giữ 15 file này (3 fontstack × 5 dải) để giảm dung lượng app; không đóng gói các dải ngoài tiếng Việt.

## Sprite

Nguồn: https://github.com/protomaps/basemaps-assets

Đã copy flavor `light` và `dark`, gồm JSON + PNG ở @1x và @2x:

`App/Resources/sprites/light.json`, `light.png`, `light@2x.json`, `light@2x.png` và tương tự cho `dark`. Chỉ giữ 8 file của hai flavor này.

## Ranh giới

Nguồn: Natural Earth 1:50m admin-0 countries.

Đã trích feature Việt Nam thành `App/Resources/geo/vietnam.geojson`. File gốc được dùng để đối chiếu: `vietnam-50m.geojson` trong workspace lịch sử.

## Style

`tools/make-styles.mjs` dùng `@protomaps/basemaps` 5.7.2, `lang: "vi"`, thêm `buildings-3d`, outline và mặt nạ ngoài Việt Nam.

Chạy:

```bash
npm ci
npm run styles
npm run check:styles
```

Style dùng placeholder `{{BUNDLE}}` và `{{MAP_FILE}}`; app thay bằng URL `file://` cục bộ lúc chạy.
