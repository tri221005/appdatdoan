# appdatdoan — BếpNhanh (Flutter Android)

Ứng dụng đặt đồ ăn Android viết bằng **Flutter + Riverpod 3 + GoRouter + SQLite (`sqflite`)**, lấy cảm hứng từ GrabFood và tập trung vào sự minh bạch chi phí, đặt nhóm chia tiền chính xác từng đồng và trải nghiệm giao hàng trực quan.

## Tính năng nổi bật
- **Đăng ký / Đăng nhập / Đăng xuất**: Lưu tài khoản trong SQLite với mật khẩu băm **PBKDF2-HMAC-SHA256** (salt ngẫu nhiên 16 byte, 10.000 vòng). Có sẵn tài khoản mẫu `demo@bepnhanh.vn` / `0901234567` (mật khẩu `123456`).
- **Trang chủ Food-First & Đổi địa chỉ nhận hàng**: Bộ lọc dinh dưỡng/ngân sách 1 chạm (`Ít dầu`, `Eat Clean`, `Chay`, `Dưới 50k`, `Giao <20p`, `Tự lấy`), đổi hoặc thêm địa chỉ nhận hàng cập nhật lại khoảng cách, phí giao và đích đến trên bản đồ.
- **Minh bạch giá trọn gói & Tối ưu mã giảm giá**: Hiển thị giá trọn gói từ đầu, so sánh 1 chạm `Giao thường / Giao ưu tiên (0 ghép đơn) / Tự đến lấy (0đ)`, tự động tối ưu cộng dồn `Shop + Ship + Payment` kèm gợi ý mở khóa mã.
- **Đặt hàng nhóm & Chia tiền chính xác**: Tạo phòng nhóm, gắn món theo thành viên, chia phí ship/giảm giá bằng phương pháp **Hamilton Largest Remainder** (lệch `0đ`), tạo mã VietQR thu tiền từng người và theo dõi trạng thái `Đã trả / Chưa trả`.
- **Thanh toán đa dạng**: Chuyển khoản **VietQR EMVCo/NAPAS** (CRC-16), Ngân hàng liên kết (OTP), **Kết hợp Ngân hàng + Tiền mặt** (nhập tự do số tiền CK & tiền mặt), và Tiền mặt COD.
- **Bản đồ giao hàng trực quan & Hoàn bù 1 chạm**: Bản đồ vector Sài Gòn mô phỏng Google Maps theo sát trạng thái đơn hàng (tài xế tới quán → chờ lấy món → rời quán → giao tới bạn) và báo cáo tình trạng món cấp mã bồi hoàn ngay lập tức.
- **Cơ sở dữ liệu SQLite (12 bảng chuẩn hóa)**: Lưu bền vững toàn bộ tài khoản, quán/món, địa chỉ, ví mã, giỏ hàng, đơn hàng, chia tiền nhóm và báo cáo sự cố, tách biệt dữ liệu theo từng người dùng.

## Chạy và kiểm thử
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Xem chi tiết kiến trúc và lược đồ SQLite tại [SPEC.md](SPEC.md).
