# Spec: BếpNhanh (Grab-Inspired Transparent Food Delivery App)

## 1. Objective & Core Feature Set

**BếpNhanh** is a Flutter Android food-ordering application inspired by GrabFood that solves GrabFood's documented UX/transparency pain points and persists all multi-user application state in **Supabase** (PostgreSQL + Supabase Auth + Row Level Security).

| # | Capability | Implementation Summary |
|---|---|---|
| 1 | **Auth (Đăng ký / Đăng nhập / Đăng xuất)** | Material 3 `AuthScreen` + GoRouter auth guard backed by **Supabase Auth** (`supabase_flutter`) and `profiles` table. Supports Email or Vietnamese Phone login (`resolve_email_by_phone` RPC) + auto-provisioned demo user (`demo@bepnhanh.vn` / `0901234567`, pass `123456`) and SQL trigger `on_auth_user_created`. |
| 2 | **Food-First Home & Dynamic Address** | 1-tap dietary/budget filters (`Ít dầu`, `Eat Clean`, `Chay`, `Dưới 50k`, `Giao <20p`, `Tự lấy`), Rain/Peak surge simulator, and `AddressPickerSheet` (5 Saigon presets + custom addresses) recalculating live distance, shipping fee, and map destination. |
| 3 | **All-In Transparent Pricing** | `PriceCalculator`: upfront all-in delivered price on cards, `0đ` hidden platform fee, and 1-tap side-by-side comparison of **Giao thường / Giao ưu tiên (0 ghép đơn) / Tự đến lấy (0đ ship)**. |
| 4 | **Smart Best-Voucher Optimizer** | `VoucherOptimizer`: evaluates stackable `Shop + Ship + Payment` vouchers vs exclusive codes, applies cashless `VIETQR10` rule, and shows live *"Thêm Xđ để mở khóa giảm Yđ"* nudges. |
| 5 | **Group Order & Exact Split-Bill** | `GroupRoomSheet` + `SplitBillCalculator` (Hamilton's Largest Remainder, `0đ` rounding drift), per-member VietQR collect dialog, Zalo text export, and per-member `Đã trả / Chưa trả` settlement tracking. |
| 6 | **Bank & Hybrid Bank + Cash Payment** | VietQR EMVCo/NAPAS (`VietQrBuilder` CRC-16/CCITT-FALSE + `qr_flutter`), Linked Bank NAPAS OTP, **Hybrid Bank + Cash** dual-input split (`HybridPaymentSplit`), and Cash COD. |
| 7 | **Live Saigon Vector Map & 1-Tap Issue Report** | Offline Google Maps-styled Saigon map (`LiveDeliveryMap` + `DeliveryRouteEngine`) with auto-advancing status and realistic shipper approach/wait-at-restaurant phases before pickup, plus 1-tap Food Condition Report issuing an instant usable compensation voucher. |

## 2. Supabase PostgreSQL Schema (`supabase/schema.sql`, `supabase/seed.sql`)

11 normalized tables managed via `AppRepository` (`lib/data/app_repository.dart`) and `SupabaseAppRepository` (`lib/data/supabase_app_repository.dart`) with strict Row Level Security (`auth.uid() = user_id`):
1. `profiles` — 1:1 with `auth.users(id)`, storing `full_name`, `email`, `phone`, `theme_mode`, and `default_dietary_tags`
2. `restaurants` — public Saigon restaurant catalog (seeded via `supabase/seed.sql`)
3. `menu_items` — dishes linked via `restaurant_id` (`ON DELETE CASCADE`)
4. `delivery_addresses` — per-user saved & selected delivery addresses (`user_id` FK)
5. `vouchers` — per-user voucher wallet & instant compensation vouchers (`user_id` FK)
6. `cart_sessions` — per-user active cart metadata & group room info (`user_id` PK/FK)
7. `cart_items` — normalized cart line items tagged by `member_name`
8. `orders` — order headers including delivery mode, payment method, `payment_bank_amount_vnd`, `payment_cash_amount_vnd`, address JSON, and group room fields
9. `order_items` — immutable order line item snapshots (`order_id` FK)
10. `order_member_splits` — per-member Hamilton split-bill totals + `is_paid` settlement status
11. `order_issue_reports` — 1-tap food condition issue reports & issued compensation codes

## 3. Tech Stack & Configuration
- **SDK**: Flutter `3.50.1+`, Dart `3.14.0+`, AGP `9.3.1`, Kotlin `2.4.20`
- **Dependencies**: `material_ui: ^1.1.0`, `flutter_riverpod: ^3.5.0`, `go_router: ^18.2.1`, `google_fonts: ^9.0.0`, `flutter_animate: ^4.5.2`, `intl: ^0.20.3`, `qr_flutter: ^4.1.0`, `supabase_flutter: ^2.8.0`
- **Config**: `--dart-define-from-file=.env.json` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) — see `.env.example`

## 4. Verification Commands
- `flutter analyze`
- `flutter test`
- `flutter build apk --debug --dart-define-from-file=.env.json`
