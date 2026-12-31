/// Compile-time Supabase configuration read from `--dart-define` /
/// `--dart-define-from-file=.env.json`.
class SupabaseConfig {
  const SupabaseConfig({
    required this.url,
    required this.anonKey,
  });

  factory SupabaseConfig.fromEnvironment() {
    return const SupabaseConfig(
      url: String.fromEnvironment('SUPABASE_URL'),
      anonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
    );
  }

  final String url;
  final String anonKey;

  static const String demoEmail = 'demo@bepnhanh.vn';
  static const String demoPhone = '0901234567';
  static const String demoPasswordHint = '123456';
  static const String demoFullName = 'Nguyễn Minh Demo';

  bool get isConfigured {
    final trimmedUrl = url.trim();
    final trimmedKey = anonKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) return false;
    if (trimmedUrl.contains('YOUR_PROJECT_REF') ||
        trimmedKey.contains('YOUR_SUPABASE_ANON_KEY')) {
      return false;
    }
    final uri = Uri.tryParse(trimmedUrl);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }
}
