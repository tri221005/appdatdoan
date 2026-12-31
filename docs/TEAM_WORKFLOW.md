# Quy Trình Làm Việc Nhóm & Phân Công Module — BếpNhanh (`appdatdoan`)

Tài liệu này quy định kiến trúc nhánh Git, ranh giới sở hữu mã nguồn (Code Ownership), quy trình Pull Request và cơ chế tránh xung đột (merge conflict) cho nhóm 3 thành viên.

---

## 1. Chiến lược nhánh (Branching Strategy)

```text
main                                    ← Bản ổn định/release (không push trực tiếp)
 └── develop                            ← Nhánh tích hợp chung (merge PR từ các nhánh tính năng)
      ├── feat/minhlong/auth-data-supabase      ← @minhlong234576-maker
      ├── feat/minhtrong/home-cart-voucher      ← @minhtrong261205
      └── feat/tamnguyen/group-payment-tracking ← @tamnguyen060505-netizen
```

### Quy tắc vàng
1. **Không commit trực tiếp lên `main` và `develop`**. Mọi thay đổi đều đi qua Pull Request (PR) từ nhánh cá nhân vào `develop`.
2. **Release lên `main`**: Khi `develop` đã qua kiểm thử (`flutter analyze` + `flutter test` + smoke test Android), Tech Lead tạo PR `develop -> main`.
3. **Nhánh con cho task mới (tùy chọn khi làm nhiều task song song)**: Đặt tên theo chuẩn `<type>/<ten>/<mo-ta-ngan>`, ví dụ:
   - `feat/minhtrong/voucher-stacking-ui`
   - `fix/tamnguyen/vietqr-crc-edgecase`
   - `chore/minhlong/rls-policy-audit`

---

## 2. Phân công vai trò & Ranh giới sở hữu mã nguồn

Để **triệt tiêu xung đột khi merge**, mỗi thành viên sở hữu trọn vẹn 1 lát cắt dọc (vertical slice: Domain Models + Services + UI + Tests):

| Thành viên (GitHub) | Vai trò | Nhánh chính | Phạm vi thư mục / file sở hữu |
|---|---|---|---|
| **@minhlong234576-maker** | Tech Lead — Auth, Supabase & Data Layer | `feat/minhlong/auth-data-supabase` | `supabase/*`, `lib/data/*`, `lib/domain/models/{user_account,address}.dart`, `lib/domain/services/auth_validator.dart`, `lib/ui/core/{providers,router}.dart`, `lib/ui/features/{auth,profile}/*`, `test/data/*`, `test/helpers/*` |
| **@minhtrong261205** | Feature Dev — Discovery, Pricing, Voucher & Cart | `feat/minhtrong/home-cart-voucher` | `lib/domain/models/{restaurant,cart,voucher}.dart`, `lib/domain/services/{price_calculator,voucher_optimizer}.dart`, `lib/ui/core/{theme,formatters}.dart`, `lib/ui/core/widgets/*`, `lib/ui/features/{home,restaurant,cart}/*` |
| **@tamnguyen060505-netizen** | Feature Dev — Group Order, Payment & Live Tracking | `feat/tamnguyen/group-payment-tracking` | `lib/domain/models/{group_order,payment,order}.dart`, `lib/domain/services/{split_bill_calculator,vietqr_builder,delivery_route_engine}.dart`, `lib/ui/features/{group,checkout,orders}/*`, `test/widget_test.dart` |

### Quy tắc xử lý file dùng chung (Shared Files)
Các file sau ảnh hưởng tới cả 3 người: `pubspec.yaml`, `lib/ui/core/providers.dart`, `lib/ui/core/router.dart`, `lib/data/app_repository.dart`, `supabase/schema.sql`, `test/domain/engines_test.dart`.
- **Ai cần sửa contract chung** (ví dụ thêm method vào `AppRepository` hoặc thêm route mới): tạo PR nhỏ riêng trước và tag `@minhlong234576-maker` review sớm để cả nhóm `rebase` theo, tránh sửa chồng chéo.
- Riêng `test/domain/engines_test.dart`: mỗi người chỉ thêm/sửa `group(...)` thuộc service mình phụ trách.

---

## 3. Ma trận Review chéo (Cross-Review Matrix)

Mỗi PR vào `develop` bắt buộc có **tối thiểu 1 Approval** trước khi merge:

| Người tạo PR | Reviewer chính (bắt buộc) | Reviewer phụ (khi đụng shared files) |
|---|---|---|
| `@minhlong234576-maker` | `@tamnguyen060505-netizen` | `@minhtrong261205` |
| `@minhtrong261205` | `@minhlong234576-maker` | `@tamnguyen060505-netizen` |
| `@tamnguyen060505-netizen` | `@minhtrong261205` | `@minhlong234576-maker` |

---

## 4. Quy ước Commit (Conventional Commits)

```text
<type>(<scope>): <mô tả ngắn gọn bằng động từ nguyên mẫu>
```

- `feat(auth): add phone login error handling for invalid OTP`
- `fix(voucher): prevent negative discount on pickup mode`
- `refactor(map): extract shipper marker animation controller`
- `test(split-bill): add edge cases for 5-member uneven split`
- `docs(workflow): update sprint backlog`

---

## 5. Quy trình làm việc hàng ngày (Daily Git Routine)

```bash
# 1. Đầu ngày: kéo code mới nhất từ develop về nhánh cá nhân
git checkout feat/<ten>/<module>
git fetch origin
git rebase origin/develop

# 2. Code trong phạm vi module của mình, kiểm tra trước khi commit
flutter analyze
flutter test

# 3. Commit nhỏ, rõ ràng và đẩy lên remote
git add <files>
git commit -m "feat(<scope>): <mo ta>"
git push -u origin feat/<ten>/<module>

# 4. Tạo Pull Request vào develop bằng GitHub CLI
gh pr create --base develop --head feat/<ten>/<module> --title "feat(<scope>): ..." --body-file .github/pull_request_template.md
```

---

## 6. Sprint 1 Backlog gợi ý (Sẵn sàng triển khai song song)

### `@minhlong234576-maker` (`feat/minhlong/auth-data-supabase`)
- [ ] Rà soát & siết chặt Supabase RLS policies, kiểm thử trường hợp session hết hạn / mất mạng.
- [ ] Hoàn thiện luồng đổi mật khẩu / cập nhật hồ sơ & lưu địa chỉ mặc định trên `ProfileScreen`.
- [ ] Bổ sung integration/repository test cho các edge case đồng bộ giỏ hàng & ví voucher.

### `@minhtrong261205` (`feat/minhtrong/home-cart-voucher`)
- [ ] Nâng cấp tìm kiếm & lọc kết hợp đa tiêu chí trên `HomeScreen` (nhiều tag dinh dưỡng + sắp xếp theo giá trọn gói / ETA).
- [ ] Tối ưu UX gợi ý mở khóa mã giảm giá trong `CartScreen` và thêm bộ test cho `PriceCalculator` + `VoucherOptimizer`.
- [ ] Chuẩn hóa Dark/Light theme & responsive layout trên các kích thước màn hình Android nhỏ.

### `@tamnguyen060505-netizen` (`feat/tamnguyen/group-payment-tracking`)
- [ ] Hoàn thiện luồng quản lý phòng nhóm (thêm/xóa thành viên, chia món nhanh, xuất bill Zalo rõ từng khoản).
- [ ] Kiểm thử toàn diện `VietQrBuilder` (CRC-16) và `HybridPaymentSplit` (cạnh biên 0đ / vượt tổng tiền).
- [ ] Nâng cấp `LiveDeliveryMap` & luồng báo cáo sự cố 1 chạm (đảm bảo mã bồi hoàn áp dụng ngay cho đơn sau).
