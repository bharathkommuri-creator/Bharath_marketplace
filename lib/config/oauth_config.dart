import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// OAuth client IDs, read from compile-time `--dart-define` flags (with an
/// automatic local `.env` fallback during `flutter run`).
///
/// These are public identifiers (not secrets), but they are still kept out of
/// source so each environment (local / prod) can use its own values. Client
/// SECRETS never belong in the app — they live only in the Supabase dashboard.
class OAuthConfig {
  OAuthConfig._();

  static const String _compiledGoogleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: '');

  static const String _compiledGoogleIosClientId =
      String.fromEnvironment('GOOGLE_IOS_CLIENT_ID', defaultValue: '');

  static const String _compiledWebRedirectUrl =
      String.fromEnvironment('OAUTH_WEB_REDIRECT_URL', defaultValue: '');

  static String _readDotEnv(String key) {
    try {
      if (dotenv.isInitialized) {
        return (dotenv.env[key] ?? '').trim();
      }
    } catch (_) {}
    return '';
  }

  /// "Web application" OAuth client ID from Google Cloud Console. Used as the
  /// `serverClientId` on Android/iOS so Google issues an ID token Supabase accepts.
  static String get googleWebClientId {
    final compiled = _compiledGoogleWebClientId.trim();
    return compiled.isNotEmpty ? compiled : _readDotEnv('GOOGLE_WEB_CLIENT_ID');
  }

  /// "iOS" OAuth client ID from Google Cloud Console.
  static String get googleIosClientId {
    final compiled = _compiledGoogleIosClientId.trim();
    return compiled.isNotEmpty ? compiled : _readDotEnv('GOOGLE_IOS_CLIENT_ID');
  }

  /// Optional fixed redirect URL for web OAuth. Falls back to current page/origin.
  static String get webRedirectUrl {
    final compiled = _compiledWebRedirectUrl.trim();
    return compiled.isNotEmpty ? compiled : _readDotEnv('OAUTH_WEB_REDIRECT_URL');
  }

  /// Web redirect target:
  /// - Always includes a trailing `/` after the origin (`http://localhost:8080/`
  ///   or `https://resalehub.in/`) so Supabase GoTrue `/**` Redirect URL rules
  ///   (`http://localhost:*/**`, `https://resalehub.in/**`) ALWAYS match instead
  ///   of falling back to the production Site URL.
  /// - Preserves active deep-link routes (e.g. `/ad?id=...` or `/#/ad?id=...`)
  ///   while resetting `/login` back to `/` and stripping stale OAuth params.
  static String resolveWebRedirectUrl({
    String? configured,
    String? origin,
    Uri? currentUri,
  }) {
    final effectiveConfigured = (configured ?? webRedirectUrl).trim();
    if (effectiveConfigured.isNotEmpty) {
      final parsed = Uri.tryParse(effectiveConfigured);
      if (parsed != null &&
          (parsed.scheme == 'http' || parsed.scheme == 'https') &&
          parsed.path.isEmpty &&
          !effectiveConfigured.endsWith('/')) {
        return '$effectiveConfigured/';
      }
      return effectiveConfigured;
    }

    if (origin != null && currentUri == null) {
      return origin.endsWith('/') ? origin : '$origin/';
    }

    final uri = currentUri ?? Uri.base;
    final rawOrigin = origin ?? uri.origin;
    final cleanOrigin = rawOrigin.endsWith('/')
        ? rawOrigin.substring(0, rawOrigin.length - 1)
        : rawOrigin;

    // Check hash fragment deep link first (Flutter Web default hash strategy, e.g. /#/ad?id=123)
    final frag = uri.fragment.trim();
    if (frag.startsWith('/') &&
        frag != '/' &&
        !frag.startsWith('/login') &&
        !frag.contains('access_token=')) {
      final fragUri = Uri.tryParse(frag);
      if (fragUri != null) {
        final cleanFragQuery = Map<String, String>.from(fragUri.queryParameters)
          ..remove('code')
          ..remove('error')
          ..remove('error_code')
          ..remove('error_description')
          ..remove('state');
        final rebuiltFrag = cleanFragQuery.isEmpty
            ? fragUri.path
            : '${fragUri.path}?${Uri(queryParameters: cleanFragQuery).query}';
        return '$cleanOrigin/#$rebuiltFrag';
      }
    }

    final path = uri.path;
    if (path.isEmpty || path == '/' || path == '/login') {
      return '$cleanOrigin/';
    }

    final filteredQuery = Map<String, String>.from(uri.queryParameters)
      ..remove('code')
      ..remove('error')
      ..remove('error_code')
      ..remove('error_description')
      ..remove('state');

    if (filteredQuery.isEmpty) {
      return '$cleanOrigin$path';
    }
    final qs = Uri(queryParameters: filteredQuery).query;
    return '$cleanOrigin$path?$qs';
  }

  /// True when native Google sign-in has the IDs it needs on this platform.
  /// Android needs the web client ID; iOS needs both web and iOS client IDs.
  static bool hasNativeGoogleConfigFor(
    TargetPlatform platform, {
    String? webClientId,
    String? iosClientId,
  }) {
    final hasWeb = (webClientId ?? googleWebClientId).trim().isNotEmpty;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return hasWeb && (iosClientId ?? googleIosClientId).trim().isNotEmpty;
    }
    return hasWeb;
  }

  static bool get hasNativeGoogleConfig =>
      hasNativeGoogleConfigFor(defaultTargetPlatform);

  /// Developer-readable explanation shown when native Google IDs are missing.
  static const String missingGoogleConfigMessage =
      'Google sign-in is not configured for this build. Rebuild with '
      '--dart-define=GOOGLE_WEB_CLIENT_ID=... (and --dart-define=GOOGLE_IOS_CLIENT_ID=... on iOS).';
}
