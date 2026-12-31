# appdatdoan — BếpNhanh (Flutter Android + Supabase)

Ứng dụng đặt đồ ăn Android viết bằng **Flutter + Riverpod 3 + GoRouter + Supabase (`supabase_flutter`)**, lấy cảm hứng từ GrabFood và tập trung vào sự minh bạch chi phí, đặt nhóm chia tiền chính xác từng đồng và trải nghiệm giao hàng trực quan.

## Tính năng nổi bật
- **Đăng ký / Đăng nhập / Đăng xuất (Supabase Auth + RLS)**: Hỗ trợ đăng nhập bằng **Email hoặc Số điện thoại** (qua RPC `resolve_email_by_phone`), mỗi tài khoản mới tự động được khởi tạo hồ sơ, 5 địa chỉ Sài Gòn và bộ mã giảm giá qua trigger SQL `on_auth_user_created`. Có sẵn nút **Đăng nhập nhanh tài khoản mẫu** (`demo@bepnhanh.vn` / `0901234567`, mật khẩu `123456`).
- **Trang chủ Food-First & Đổi địa chỉ nhận hàng**: Bộ lọc dinh dưỡng/ngân sách 1 chạm (`Ít dầu`, `Eat Clean`, `Chay`, `Dưới 50k`, `Giao <20p`, `Tự lấy`), đổi hoặc thêm địa chỉ nhận hàng cập nhật lại khoảng cách, phí giao và đích đến trên bản đồ.
- **Minh bạch giá trọn gói & Tối ưu mã giảm giá**: Hiển thị giá trọn gói từ đầu, so sánh 1 chạm `Giao thường / Giao ưu tiên (0 ghép đơn) / Tự đến lấy (0đ)`, tự động tối ưu cộng dồn `Shop + Ship + Payment` kèm gợi ý mở khóa mã.
- **Đặt hàng nhóm & Chia tiền chính xác**: Tạo phòng nhóm, gắn món theo thành viên, chia phí ship/giảm giá bằng phương pháp **Hamilton Largest Remainder** (lệch `0đ`), tạo mã VietQR thu tiền từng người và theo dõi trạng thái `Đã trả / Chưa trả`.
- **Thanh toán đa dạng**: Chuyển khoản **VietQR EMVCo/NAPAS** (CRC-16), Ngân hàng liên kết (OTP), **Kết hợp Ngân hàng + Tiền mặt** (nhập tự do số tiền CK & tiền mặt), và Tiền mặt COD.
- **Bản đồ giao hàng trực quan & Hoàn bù 1 chạm**: Bản đồ vector Sài Gòn mô phỏng Google Maps theo sát trạng thái đơn hàng (tài xế tới quán → chờ lấy món → rời quán → giao tới bạn) và báo cáo tình trạng món cấp mã bồi hoàn ngay lập tức.
- **Cơ sở dữ liệu Supabase PostgreSQL (11 bảng + RLS)**: Toàn bộ hồ sơ, tùy chọn giao diện (`theme_mode`, `default_dietary_tags`), quán/món, địa chỉ, ví mã, giỏ hàng, đơn hàng, chia tiền nhóm và báo cáo sự cố được lưu tập trung trên Supabase và cô lập theo `auth.uid()`.

## Thiết lập Supabase

1. Tạo project mới trên [Supabase](https://supabase.com).
2. Trong **Authentication → Providers → Email**, tắt **Confirm email** nếu muốn đăng ký xong vào app ngay (khớp với luồng trải nghiệm nhanh).
3. Mở **SQL Editor** và chạy lần lượt 2 file:
   - [`supabase/schema.sql`](supabase/schema.sql) — tạo 11 bảng, index, RLS policies, hàm RPC (`resolve_email_by_phone`, `check_registration_availability`) và trigger `on_auth_user_created`.
   - [`supabase/seed.sql`](supabase/seed.sql) — nạp 8 quán ăn Sài Gòn và toàn bộ thực đơn mẫu.
4. Tạo file `.env.json` từ mẫu [`.env.example`](.env.example) (file `.env.json` đã được ignore trong `.gitignore`):

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_ANON_KEY": "your-supabase-anon-key"
}
```

## Chạy và kiểm thử
```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=.env.json
flutter build apk --debug --dart-define-from-file=.env.json
```

Xem chi tiết kiến trúc và lược đồ Supabase tại [SPEC.md](SPEC.md).
