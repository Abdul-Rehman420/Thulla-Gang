/// Configuration for Online Friends (Different Wi-Fi / 4G / 5G) mode via Supabase Realtime.
///
/// The Supabase URL and Anon (Publishable) Key are safe client-side public keys
/// used only for Realtime Broadcast channels (no user accounts or cloud database required).
/// Can be configured here, via `--dart-define`, or inside the app's Online Settings.
class SupabaseOnlineConfig {
  const SupabaseOnlineConfig._();

  /// Permanent free GitHub Pages web link for friends without the Android APK.
  static const String onlineWebBaseUrl =
      'https://abdul-rehman420.github.io/Thulla-Gang/';

  /// Default Supabase Project URL (can be overridden via --dart-define=SUPABASE_URL=...).
  static const String defaultUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://kzwnaybcwwlihckqygnf.supabase.co',
  );

  /// Default Supabase Anon / Publishable Key (can be overridden via --dart-define=SUPABASE_ANON_KEY=...).
  static const String defaultAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_hbnGrwAIVMisfuX08KyM6Q_6goTxkFb',
  );

  /// Active runtime overrides (persisted in LocalStorage if set by user in-app).
  static String _runtimeUrl = defaultUrl;
  static String _runtimeAnonKey = defaultAnonKey;

  static String get url => _runtimeUrl.trim();
  static String get anonKey => _runtimeAnonKey.trim();

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static void configure({required String url, required String anonKey}) {
    _runtimeUrl = url.trim();
    _runtimeAnonKey = anonKey.trim();
  }

  /// Builds the Supabase Realtime Phoenix WebSocket URI for the configured project.
  static Uri? buildRealtimeWsUri() {
    if (!isConfigured) return null;
    final parsed = Uri.tryParse(url);
    if (parsed == null || parsed.host.isEmpty) return null;
    final wsScheme = parsed.scheme == 'http' ? 'ws' : 'wss';
    return Uri(
      scheme: wsScheme,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
      path: '/realtime/v1/websocket',
      queryParameters: {
        'apikey': anonKey,
        'vsn': '1.0.0',
      },
    );
  }

  /// Builds the permanent shareable invite URL for Online Friends mode.
  static String buildOnlineInviteUrl(String roomCode) {
    final cleanCode = roomCode.trim().toUpperCase();
    return '${onlineWebBaseUrl}?online=$cleanCode';
  }
}
