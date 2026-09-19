# Ảnh thuyền trung tâm

`boat_hero.png` là tài nguyên **bắt buộc**: nó được khai báo trong
`RESOURCES` của `qt_add_qml_module`, nên nếu thiếu file thì CMake sẽ lỗi ngay
ở bước configure.

Ảnh được nhúng vào resource tại:

```
qrc:/qt/qml/EBoatHMI/assets/boat/boat_hero.png
```

`qml/components/BoatHero.qml` trỏ tới nó bằng đường dẫn tương đối
`../../assets/boat/boat_hero.png`, tự phân giải theo URI của QML module.

## Yêu cầu khi thay ảnh

- PNG **nền trong suốt** (alpha).
- Góc nhìn chéo từ trên xuống, **mũi hướng lên trên-phải, đuôi ở dưới-trái**.
- Viền trong suốt trên/dưới nên đối xứng, vì `BoatHero.qml` căn giữa hộp ảnh
  để căn giữa thân thuyền.
- Tỷ lệ nào cũng được: `BoatHero.qml` đọc `implicitWidth/implicitHeight` của
  ảnh rồi tính khung lớn nhất vừa vùng Boat Hero mà không méo và không cắt.
  Ảnh hiện tại là 1448 × 1086 (4:3).
- Không cần vẽ bóng hay mặt nước: quầng sáng cyan và vệt nước do QML vẽ bên
  dưới, căn theo trục thân thuyền.

## Nếu đổi phối cảnh ảnh

Bốn hằng số trong `BoatHero.qml` mô tả vị trí đuôi và mũi thuyền theo tỷ lệ
của ảnh (`sternU`, `sternV`, `bowU`, `bowV`). Chúng quyết định góc nghiêng của
quầng sáng và hướng của vệt nước, nên phải đo lại nếu ảnh mới có phối cảnh
khác.
