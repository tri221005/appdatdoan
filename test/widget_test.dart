import 'package:doan_app_dacdoan/data/app_database.dart';
import 'package:doan_app_dacdoan/data/app_repository.dart';
import 'package:doan_app_dacdoan/domain/services/password_hasher.dart';
import 'package:doan_app_dacdoan/main.dart';
import 'package:doan_app_dacdoan/ui/core/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const testHasher = PasswordHasher(iterations: 100);

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    sqfliteFfiInit();
  });

  Future<AppRepository> pumpBepNhanh(
    WidgetTester tester, {
    bool loggedIn = true,
    Duration? autoProgressInterval,
  }) async {
    final database = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
      hasher: testHasher,
    );
    addTearDown(database.close);
    final repo = AppRepository(database, hasher: testHasher);

    if (loggedIn) {
      await repo.login(
        identifier: AppDatabase.demoEmail,
        password: AppDatabase.demoPasswordHint,
      );
    }

    final bootstrap = await repo.loadBootstrapData();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRepositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(bootstrap),
          if (autoProgressInterval != null)
            orderAutoProgressIntervalProvider
                .overrideWithValue(autoProgressInterval),
        ],
        child: const BepNhanhApp(),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets(
      'Auth flow: unauthenticated -> Register -> Home -> Profile -> Logout -> Login',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(tester, loggedIn: false);

    // 1. Lands on Login screen when unauthenticated.
    expect(find.text('Đăng nhập nhanh tài khoản mẫu'), findsOneWidget);

    // 2. Switch to Register mode and create a brand-new SQLite account.
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Họ và tên'),
      'Lê Hoàng Nam',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'nam@bepnhanh.vn',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Số điện thoại'),
      '0909111222',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Mật khẩu (tối thiểu 6 ký tự)'),
      'matkhau123',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Xác nhận mật khẩu'),
      'matkhau123',
    );

    final createBtn = find.text('Tạo tài khoản mới');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    // 3. Redirected straight to Home!
    expect(find.textContaining('Giao tới · Nhà riêng'), findsOneWidget);

    // 4. Open Profile tab -> verify new user details persisted in SQLite.
    await tester.tap(find.text('Tài khoản'));
    await tester.pumpAndSettle();

    expect(find.text('Lê Hoàng Nam'), findsOneWidget);
    expect(find.textContaining('nam@bepnhanh.vn'), findsOneWidget);

    // 5. Tap Logout -> confirm -> returns to Auth screen.
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất').last);
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập nhanh tài khoản mẫu'), findsOneWidget);

    // 6. Log back in with the newly registered account!
    await tester.enterText(
      find.widgetWithText(TextField, 'Email hoặc Số điện thoại'),
      '0909111222',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Mật khẩu'),
      'matkhau123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Giao tới · Nhà riêng'), findsOneWidget);
  });

  testWidgets('Home shows upfront all-in prices and 1-tap dietary filter works',
      (tester) async {
    await pumpBepNhanh(tester);

    expect(find.textContaining('Giao tới · Nhà riêng'), findsOneWidget);
    expect(find.textContaining('Trọn gói từ'), findsWidgets);
    expect(find.text('Phở Thìn Bờ Hồ 1955'), findsOneWidget);

    // Tap 'Chay' 1-tap dietary filter chip.
    await tester.tap(find.text('Chay'));
    await tester.pumpAndSettle();

    expect(find.text('Chay An Lạc · Bếp Thuần Thực Vật'), findsOneWidget);
    expect(find.text('Phở Thìn Bờ Hồ 1955'), findsNothing);
  });

  testWidgets(
      'End-to-end group cart, auto split-bill, priority checkout, and 1-tap issue report',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(tester);

    // 1. Open Phở Thìn restaurant.
    await tester.tap(find.text('Phở Thìn Bờ Hồ 1955'));
    await tester.pumpAndSettle();

    // 2. Add signature dish for 'Tôi', then switch member to 'Minh' and add dish.
    final addMe = find.text('Thêm (Tôi)').first;
    await tester.ensureVisible(addMe);
    await tester.pumpAndSettle();
    await tester.tap(addMe);
    await tester.pumpAndSettle();

    final minhChip = find.text('Minh');
    await tester.ensureVisible(minhChip);
    await tester.pumpAndSettle();
    await tester.tap(minhChip);
    await tester.pumpAndSettle();

    final addMinh = find.text('Thêm (Minh)').first;
    await tester.ensureVisible(addMinh);
    await tester.pumpAndSettle();
    await tester.tap(addMinh);
    await tester.pumpAndSettle();

    // 3. Navigate to Group Cart via sticky bottom CTA.
    await tester.tap(find.textContaining('Giỏ nhóm (2 món)'));
    await tester.pumpAndSettle();

    expect(find.text('Tự tối ưu mã giảm sâu nhất'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Chia tiền tự động (Chính xác từng đồng)'),
      200,
    );
    expect(find.text('Chia tiền tự động (Chính xác từng đồng)'), findsOneWidget);
    expect(find.textContaining('Tôi (1 món)'), findsOneWidget);
    expect(find.textContaining('Minh (1 món)'), findsOneWidget);

    // 4. Proceed to Transparent Checkout & choose Priority (0 batch stops).
    await tester.tap(find.text('So sánh cách giao & Thanh toán'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Giao ưu tiên'));
    await tester.pumpAndSettle();

    // 5. Pay via VietQR Bank Transfer (select MB Bank -> confirm QR) -> Live Map Tracking.
    final checkoutScroll = find.byType(Scrollable).first;
    final mbChip = find.text('MB Bank');
    await tester.scrollUntilVisible(
      mbChip,
      200,
      scrollable: checkoutScroll,
    );
    await tester.ensureVisible(mbChip);
    await tester.pumpAndSettle();
    await tester.tap(mbChip);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Minh bạch chi phí chi tiết'),
      200,
      scrollable: checkoutScroll,
    );
    expect(find.text('Minh bạch chi phí chi tiết'), findsOneWidget);

    await tester.tap(find.text('Thanh toán VietQR (MB)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chuyển khoản VietQR · MB Bank'), findsOneWidget);
    final confirmTransfer = find.textContaining('Tôi đã chuyển khoản');
    await tester.ensureVisible(confirmTransfer);
    await tester.pumpAndSettle();
    await tester.tap(confirmTransfer);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Giao thẳng — 0 điểm dừng phụ'),
      findsOneWidget,
    );
    expect(find.textContaining('Biển số'), findsOneWidget);

    // 6. Submit 1-tap Food Condition Report -> instant voucher!
    final reportBtn = find.text('Báo cáo tình trạng món (Hoàn mã ngay)');
    await tester.scrollUntilVisible(reportBtn, 250);
    await tester.ensureVisible(reportBtn);
    await tester.pumpAndSettle();
    await tester.tap(reportBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Gửi & nhận mã'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Đã hoàn bù tức thì'), findsOneWidget);
    expect(find.textContaining('BU-NGUOI-'), findsWidgets);
  });

  testWidgets('Placed order automatically advances statuses over time',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(
      tester,
      autoProgressInterval: const Duration(milliseconds: 80),
    );

    await tester.tap(find.text('Phở Thìn Bờ Hồ 1955'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm (Tôi)').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Giỏ nhóm (1 món)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('So sánh cách giao & Thanh toán'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Thanh toán VietQR'));
    await tester.pumpAndSettle();
    final confirmBtn = find.textContaining('Tôi đã chuyển khoản');
    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(find.text('Đã xác nhận'), findsWidgets);

    // Let auto-progress advance 2 steps (confirmed -> preparing -> pickingUp).
    await tester.pump(const Duration(milliseconds: 90));
    await tester.pump(const Duration(milliseconds: 90));
    await tester.pumpAndSettle();

    expect(find.text('Tài xế đã lấy món'), findsWidgets);
  });

  testWidgets('User can switch delivery address and add a custom address',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(tester);

    // 1. Open Address Picker from Home header and select preset 'Văn phòng Q1'.
    await tester.tap(find.text('Đổi'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn địa điểm nhận hàng'), findsOneWidget);
    await tester.tap(find.text('Văn phòng Q1'));
    await tester.pumpAndSettle();

    expect(find.text('Giao tới · Văn phòng Q1'), findsOneWidget);
    expect(find.text('68 Nguyễn Huệ, Quận 1, TP.HCM'), findsOneWidget);

    // 2. Open Address Picker again and add a brand-new custom address.
    await tester.tap(find.text('Đổi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhập mới'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Tên gợi nhớ (ví dụ: Công ty, Nhà bạn)'),
      'Nhà bạn Minh',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Số nhà, tên đường *'),
      '120 Lê Hồng Phong',
    );
    await tester.tap(find.text('Quận 5'));
    await tester.pumpAndSettle();

    final saveBtn = find.text('Lưu & Giao tới địa chỉ này');
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Giao tới · Nhà bạn Minh'), findsOneWidget);
    expect(find.textContaining('120 Lê Hồng Phong'), findsOneWidget);
  });

  testWidgets(
      'Group room creation, per-member VietQR collect dialog, and settlement tracking',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(tester);

    // 1. Open Group Room creator from Home, name room, and add custom friend 'Hùng'.
    await tester.tap(find.text('Tạo nhóm'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Tên phòng nhóm'),
      'Team Dự Án',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Thêm tên thành viên mới'),
      'Hùng',
    );
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mở phòng Đặt nhóm & Chọn món'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Đang đặt nhóm: Team Dự Án'), findsOneWidget);

    // 2. Order dishes for 'Hùng' (now active) and 'Tôi'.
    await tester.tap(find.text('Phở Thìn Bờ Hồ 1955'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm (Hùng)').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tôi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm (Tôi)').first);
    await tester.pumpAndSettle();

    // 3. Open Group Cart & test individual VietQR collect dialog for 'Hùng'.
    await tester.tap(find.textContaining('Giỏ nhóm (2 món)'));
    await tester.pumpAndSettle();

    final qrButton = find.byTooltip('Tạo mã QR thu tiền Hùng');
    await tester.scrollUntilVisible(qrButton, 200);
    await tester.ensureVisible(qrButton);
    await tester.pumpAndSettle();
    await tester.tap(qrButton);
    await tester.pumpAndSettle();

    expect(find.text('QR thu tiền · Hùng'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();

    // 4. Checkout via VietQR -> verify Group Settlement card on Order Tracking.
    await tester.tap(find.text('So sánh cách giao & Thanh toán'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Thanh toán VietQR'));
    await tester.pumpAndSettle();
    final confirmBtn = find.textContaining('Tôi đã chuyển khoản');
    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    final settleTitle = find.text('Thu tiền nhóm (1/2 đã trả)');
    await tester.scrollUntilVisible(settleTitle, 250);
    expect(settleTitle, findsOneWidget);

    // Mark 'Hùng' as paid -> becomes 2/2 đã trả!
    final unpaidChip = find.text('Chưa trả');
    await tester.ensureVisible(unpaidChip);
    await tester.pumpAndSettle();
    await tester.tap(unpaidChip);
    await tester.pumpAndSettle();

    expect(find.text('Thu tiền nhóm (2/2 đã trả)'), findsOneWidget);
  });

  testWidgets(
      'Hybrid Bank + Cash payment allows entering bank/cash split and reflects on receipt',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpBepNhanh(tester);

    // 1. Add a dish and go to Checkout.
    await tester.tap(find.text('Phở Thìn Bờ Hồ 1955'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm (Tôi)').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Giỏ nhóm (1 món)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('So sánh cách giao & Thanh toán'));
    await tester.pumpAndSettle();

    // 2. Select Hybrid Bank + Cash method.
    final checkoutScroll = find.byType(Scrollable).first;
    final hybridOption = find.text('Kết hợp Ngân hàng + Tiền mặt');
    await tester.scrollUntilVisible(
      hybridOption,
      200,
      scrollable: checkoutScroll,
    );
    await tester.ensureVisible(hybridOption);
    await tester.pumpAndSettle();
    await tester.tap(hybridOption);
    await tester.pumpAndSettle();

    // 3. Enter 30.000đ for Bank transfer -> Cash auto-updates to remainder.
    final bankField = find.widgetWithText(
      TextField,
      'Số tiền chuyển khoản VCB (đ)',
    );
    await tester.scrollUntilVisible(
      bankField,
      200,
      scrollable: checkoutScroll,
    );
    await tester.ensureVisible(bankField);
    await tester.pumpAndSettle();
    await tester.enterText(bankField, '30000');
    await tester.pumpAndSettle();

    expect(find.textContaining('Hợp lệ: CK 30.000đ (VCB) + Tiền mặt'),
        findsOneWidget);

    // 4. Open VietQR sheet for only the 30.000đ bank portion & confirm.
    await tester.tap(find.textContaining('CK 30.000đ + TM'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chuyển khoản trước 30.000đ'), findsOneWidget);
    final confirmBtn = find.text('Tôi đã chuyển khoản · 30.000đ');
    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    // 5. Verify Order Tracking receipt displays both bank paid and cash due.
    final bankPaidText =
        find.textContaining('Đã CK VietQR Vietcombank: 30.000đ');
    await tester.scrollUntilVisible(bankPaidText, 250);
    expect(bankPaidText, findsOneWidget);
    expect(find.textContaining('Cần trả tiền mặt cho tài xế:'), findsOneWidget);
  });
}
