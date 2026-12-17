import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/oauth_config.dart';

/// Result of a social sign-in attempt.
enum SocialAuthOutcome {
  /// Signed in natively; [SocialAuthResult.user] is set.
  signedIn,

  /// Web OAuth started; the browser is navigating to the provider.
  redirecting,

  /// The user closed the account picker / sheet. Not an error.
  cancelled,
}

class SocialAuthResult {
  final SocialAuthOutcome outcome;
  final User? user;
  final String? appleFullName;

  const SocialAuthResult(this.outcome, {this.user, this.appleFullName});
}

/// A friendly, user-presentable failure.
class SocialAuthException implements Exception {
  final String message;
  const SocialAuthException(this.message);

  @override
  String toString() => message;
}

/// Google (web + native) and Apple (native iOS/macOS) sign-in via Supabase Auth.
class SocialAuthService {
  SocialAuthService._();

  static bool _googleInitialized = false;

  static SupabaseClient get _client => Supabase.instance.client;

  // ---------------------------------------------------------------------------
  // Pure helpers (unit tested)
  // ---------------------------------------------------------------------------

  /// Cryptographically secure URL-safe nonce.
  static String generateRawNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  /// Lowercase hex SHA-256 digest (Apple expects the hashed nonce).
  static String sha256OfString(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  /// Joins Apple's first-login given/family names; null when both are empty.
  static String? combineAppleName(String? givenName, String? familyName) {
    final parts = [givenName, familyName]
        .map((p) => (p ?? '').trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    return parts.join(' ');
  }

  static bool get isApplePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  // ---------------------------------------------------------------------------
  // Google
  // ---------------------------------------------------------------------------

  static Future<SocialAuthResult> signInWithGoogle() async {
    if (kIsWeb) {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: OAuthConfig.resolveWebRedirectUrl(),
      );
      return const SocialAuthResult(SocialAuthOutcome.redirecting);
    }

    if (!OAuthConfig.hasNativeGoogleConfig) {
      throw const SocialAuthException(OAuthConfig.missingGoogleConfigMessage);
    }

    try {
      await _ensureGoogleInitialized();
      final account = await GoogleSignIn.instance.authenticate();

      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const SocialAuthException(
          'Google did not return an ID token. Check the Web client ID configuration.',
        );
      }

      const scopes = <String>['email', 'profile'];
      final authClient = account.authorizationClient;
      var authorization = await authClient.authorizationForScopes(scopes);
      authorization ??= await authClient.authorizeScopes(scopes);

      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: authorization.accessToken,
      );
      final user = response.user;
      if (user == null) {
        throw const SocialAuthException('Google sign-in did not return a user.');
      }
      return SocialAuthResult(SocialAuthOutcome.signedIn, user: user);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return const SocialAuthResult(SocialAuthOutcome.cancelled);
      }
      debugPrint('[SocialAuthService] Google sign-in failed: $e');
      throw const SocialAuthException(
        'Google sign-in failed. Please try again.',
      );
    }
  }

  static Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    await GoogleSignIn.instance.initialize(
      clientId: isIos ? OAuthConfig.googleIosClientId : null,
      serverClientId: OAuthConfig.googleWebClientId,
    );
    _googleInitialized = true;
  }

  /// Clears the native Google session so the account picker shows next time.
  static Future<void> signOutGoogle() async {
    if (kIsWeb || !_googleInitialized) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('[SocialAuthService] Google signOut notice: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Apple (native iOS / macOS)
  // ---------------------------------------------------------------------------

  static Future<SocialAuthResult> signInWithApple() async {
    if (!isApplePlatform) {
      throw const SocialAuthException(
        'Sign in with Apple is only available on iPhone, iPad and Mac.',
      );
    }

    try {
      final rawNonce = generateRawNonce();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256OfString(rawNonce),
      );

      final idToken = credential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw const SocialAuthException(
          'Apple did not return an identity token. Please try again.',
        );
      }

      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      final user = response.user;
      if (user == null) {
        throw const SocialAuthException('Apple sign-in did not return a user.');
      }

      return SocialAuthResult(
        SocialAuthOutcome.signedIn,
        user: user,
        appleFullName: combineAppleName(
          credential.givenName,
          credential.familyName,
        ),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return const SocialAuthResult(SocialAuthOutcome.cancelled);
      }
      debugPrint('[SocialAuthService] Apple sign-in failed: $e');
      throw const SocialAuthException(
        'Apple sign-in failed. Please try again.',
      );
    }
  }
}
