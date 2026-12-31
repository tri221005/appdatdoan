import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/app_repository.dart';
import 'data/supabase_app_repository.dart';
import 'data/supabase_config.dart';
import 'ui/core/providers.dart';
import 'ui/core/router.dart';
import 'ui/core/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final config = SupabaseConfig.fromEnvironment();
  if (!config.isConfigured) {
    runApp(const _SupabaseSetupApp());
    return;
  }

  await Supabase.initialize(
    url: config.url.trim(),
    publishableKey: config.anonKey.trim(),
  );

  final repository = SupabaseAppRepository(Supabase.instance.client);
  runApp(_BootstrapHost(repository: repository));
}

class _BootstrapHost extends StatefulWidget {
  const _BootstrapHost({required this.repository});

  final AppRepository repository;

  @override
  State<_BootstrapHost> createState() => _BootstrapHostState();
}

class _BootstrapHostState extends State<_BootstrapHost> {
  late Future<AppBootstrapData> _bootstrapFuture;

  @override
  void initState() {
    super.initState();
    _bootstrapFuture = widget.repository.loadBootstrapData();
  }

  void _retry() {
    setState(() {
      _bootstrapFuture = widget.repository.loadBootstrapData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppBootstrapData>(
      future: _bootstrapFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            title: 'BếpNhanh',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
            home: const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Đang kết nối Supabase & tải thực đơn...'),
                  ],
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          final error = snapshot.error;
          final isUnseeded = error is CatalogNotSeededException;
          return MaterialApp(
            title: 'BếpNhanh',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
            home: _BootstrapErrorScreen(
              title: isUnseeded
                  ? 'Chưa nạp dữ liệu quán ăn trên Supabase'
                  : 'Không thể kết nối Supabase',
              message: isUnseeded
                  ? error.toString()
                  : 'Hãy kiểm tra kết nối mạng, SUPABASE_URL / SUPABASE_ANON_KEY, và đảm bảo đã chạy supabase/schema.sql + supabase/seed.sql.\n\nChi tiết: $error',
              onRetry: _retry,
            ),
          );
        }

        return ProviderScope(
          overrides: [
            appRepositoryProvider.overrideWithValue(widget.repository),
            bootstrapDataProvider.overrideWithValue(snapshot.data!),
          ],
          child: const BepNhanhApp(),
        );
      },
    );
  }
}

class _SupabaseSetupApp extends StatelessWidget {
  const _SupabaseSetupApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BếpNhanh',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      home: const _BootstrapErrorScreen(
        title: 'Thiếu cấu hình Supabase',
        message:
            'Ứng dụng cần SUPABASE_URL và SUPABASE_ANON_KEY qua --dart-define hoặc --dart-define-from-file=.env.json.\n\n'
            'Các bước chạy nhanh:\n'
            '1. Chạy supabase/schema.sql và supabase/seed.sql trong Supabase SQL Editor.\n'
            '2. Tạo file .env.json từ .env.example và điền URL + Anon Key.\n'
            '3. Chạy: flutter run --dart-define-from-file=.env.json',
      ),
    );
  }
}

class _BootstrapErrorScreen extends StatelessWidget {
  const _BootstrapErrorScreen({
    required this.title,
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: cs.error,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        message,
                        style: textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (onRetry != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Thử lại'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BepNhanhApp extends ConsumerWidget {
  const BepNhanhApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'BếpNhanh',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      routerConfig: router,
    );
  }
}
