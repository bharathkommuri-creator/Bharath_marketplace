import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/profile.dart';
import '../services/image_processing_service.dart';
import '../services/push_notification_service.dart';
import '../services/social_auth_service.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  Profile? _currentProfile;
  bool _isLoggedIn = false;
  bool _isLoading = false;
  bool _isUploadingAvatar = false;
  bool _isSavingProfile = false;
  bool _isPasswordRecovery = false;
  String? _lastError;
  String? _syncingUserId;
  StreamSubscription<AuthState>? _authSub;

  Profile? get currentProfile => _currentProfile;
  UserRole get currentRole => _currentProfile?.role ?? UserRole.buyer;
  bool get isLoggedIn => _isLoggedIn;
  bool get isAdmin => _isLoggedIn && (_currentProfile?.isAdmin ?? false);
  bool get isLoading => _isLoading;
  bool get isUploadingAvatar => _isUploadingAvatar;
  bool get isSavingProfile => _isSavingProfile;
  bool get isPasswordRecovery => _isPasswordRecovery;
  String? get lastError => _lastError;

  AuthProvider() {
    _initSupabaseSession();
    _listenToAuthEvents();
  }

  void _listenToAuthEvents() {
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        if (data.event == AuthChangeEvent.passwordRecovery) {
          _isPasswordRecovery = true;
          notifyListeners();
        }
        // Covers web OAuth redirects (initialSession / signedIn / tokenRefreshed).
        if ((data.event == AuthChangeEvent.initialSession ||
                data.event == AuthChangeEvent.signedIn ||
                data.event == AuthChangeEvent.tokenRefreshed) &&
            !_isLoggedIn &&
            data.session != null) {
          _syncSessionUser(data.session!.user.id);
        }
      });
    } catch (e) {
      debugPrint('[AuthProvider] Auth state listener notice: $e');
    }
  }

  /// Dismisses the password recovery screen after completion or cancellation.
  void clearPasswordRecovery() {
    if (!_isPasswordRecovery) return;
    _isPasswordRecovery = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  /// Restores active Supabase Auth session on app launch (including a fallback
  /// URL code/token exchange on Web if an OAuth callback URL is still present).
  Future<void> _initSupabaseSession() async {
    try {
      var session = Supabase.instance.client.auth.currentSession;
      if (session == null && kIsWeb) {
        final base = Uri.base;
        final hasOAuthParam = base.queryParameters.containsKey('code') ||
            base.fragment.contains('access_token=');
        if (hasOAuthParam) {
          try {
            final res =
                await Supabase.instance.client.auth.getSessionFromUrl(base);
            session = res.session;
          } catch (urlErr) {
            debugPrint('[AuthProvider] Web OAuth URL exchange notice: $urlErr');
          }
        }
      }
      if (session != null) {
        await _syncSessionUser(session.user.id);
      }
    } catch (e) {
      debugPrint('[AuthProvider] Supabase session init notice: $e');
    }
  }

  /// Validates a mobile number by stripping spaces, `+`, `-`, and parentheses
  /// and requiring 7–15 digits. Returns null when valid, or an error string.
  static String? validateMobileNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Please enter your mobile number.';
    }
    final digitsOnly = trimmed.replaceAll(RegExp(r'[\s+\-()]'), '');
    if (!RegExp(r'^\d{7,15}$').hasMatch(digitsOnly)) {
      return 'Please enter a valid mobile number (7–15 digits).';
    }
    return null;
  }

  /// Loads the profile for an already-authenticated Supabase user.
  Future<void> _syncSessionUser(String userId) async {
    if (_isLoggedIn || _syncingUserId == userId) return;
    _syncingUserId = userId;
    try {
      final profile = await _fetchProfileFromSupabase(userId);
      if (profile != null && !_isLoggedIn) {
        _currentProfile = profile;
        _isLoggedIn = true;
        _isLoading = false;
        notifyListeners();
        unawaited(
          PushNotificationService.registerDeviceForAuthenticatedUser(profile.id),
        );
      }
    } catch (e) {
      debugPrint('[AuthProvider] Session sync notice: $e');
    } finally {
      if (_syncingUserId == userId) {
        _syncingUserId = null;
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Social sign-in (Google on Web/Android/iOS, Apple on iOS/macOS)
  // ---------------------------------------------------------------------------

  /// Returns true when a session was established in-app. On web, Google OAuth
  /// redirects away, so this returns false without setting an error.
  Future<bool> signInWithGoogle() => _runSocialSignIn(
        SocialAuthService.signInWithGoogle,
      );

  Future<bool> signInWithApple() => _runSocialSignIn(
        SocialAuthService.signInWithApple,
      );

  Future<bool> _runSocialSignIn(
    Future<SocialAuthResult> Function() attempt,
  ) async {
    if (_isLoading) return false;
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      final result = await attempt();

      if (result.outcome != SocialAuthOutcome.signedIn || result.user == null) {
        // Cancelled (silent) or web redirect in progress.
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final user = result.user!;

      // Apple only sends the name on the very first sign-in: persist it now.
      final appleName = result.appleFullName;
      if (appleName != null) {
        await _persistFullName(user.id, appleName);
      }

      final profile = await _fetchProfileFromSupabase(user.id);
      if (profile == null) {
        throw const AuthException('Your account profile could not be loaded.');
      }
      _currentProfile = appleName != null
          ? profile.copyWith(fullName: appleName)
          : profile;
      _isLoggedIn = true;
      _isLoading = false;
      notifyListeners();
      unawaited(
        PushNotificationService.registerDeviceForAuthenticatedUser(user.id),
      );
      return true;
    } on SocialAuthException catch (e) {
      _isLoading = false;
      _lastError = e.message;
      notifyListeners();
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] Social sign-in error: $e');
      _setFailure('Unable to sign in. Please try again.');
    }
    return false;
  }

  Future<void> _persistFullName(String userId, String fullName) async {
    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'full_name': fullName})
          .eq('id', userId);
    } catch (e) {
      debugPrint('[AuthProvider] Apple name profile update notice: $e');
    }
    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(data: {'full_name': fullName}));
    } catch (e) {
      debugPrint('[AuthProvider] Apple name metadata update notice: $e');
    }
  }

  /// Production Supabase Signup
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? phone,
    String? businessName,
  }) async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    if (role != UserRole.buyer) {
      _setFailure('New accounts must be registered as buyers.');
      return false;
    }

    final cleanPhone = phone?.trim();
    if (cleanPhone != null && cleanPhone.isNotEmpty) {
      final phoneError = validateMobileNumber(cleanPhone);
      if (phoneError != null) {
        _setFailure(phoneError);
        return false;
      }
    }

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: kIsWeb ? Uri.base.origin : null,
        data: {
          'full_name': fullName.trim(),
          // Account roles are assigned server-side. Never trust role metadata
          // supplied by a client during public registration.
          'role': UserRole.buyer.dbValue,
          if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
          if (businessName != null) 'business_name': businessName.trim(),
        },
      );

      if (response.user == null) {
        throw const AuthException('Account creation did not return a user.');
      }

      // With email confirmation enabled Supabase creates a user but no session.
      // The app must not grant authenticated access until confirmation is done.
      if (response.session == null) {
        _setFailure(
            'Check your email and confirm your account before signing in.');
        return false;
      }

      final profile = await _fetchProfileFromSupabase(response.user!.id);
      if (profile == null) {
        throw const AuthException(
            'Your account was created, but its profile is not ready. Please sign in again shortly.');
      }

      _currentProfile = profile;
      _isLoggedIn = true;
      _isLoading = false;
      notifyListeners();
      unawaited(
        PushNotificationService.registerDeviceForAuthenticatedUser(profile.id),
      );
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signUp exception: $e');
      _setFailure('Unable to create your account. Please try again.');
    }
    return false;
  }

  /// Production Supabase login. Roles always come from the profile record.
  Future<bool> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty || password.isEmpty) {
        throw const AuthException(
            'Enter both your email address and password.');
      }

      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );
      if (response.user == null) {
        throw const AuthException('Sign in did not return a user.');
      }

      final profile = await _fetchProfileFromSupabase(response.user!.id);
      if (profile == null) {
        throw const AuthException('Your account profile could not be loaded.');
      }

      _currentProfile = profile;
      _isLoggedIn = true;
      _isLoading = false;
      notifyListeners();
      unawaited(
        PushNotificationService.registerDeviceForAuthenticatedUser(profile.id),
      );
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signIn error: $e');
      _setFailure('Unable to sign in. Please try again.');
    }
    return false;
  }

  /// Send Password Recovery Email
  Future<bool> sendPasswordReset(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty) {
        throw const AuthException('Please enter your email address.');
      }
      await Supabase.instance.client.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: kIsWeb ? Uri.base.origin : null,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      _setFailure('Unable to send password reset email. Please try again.');
    }
    return false;
  }

  /// Send Magic Link / Passwordless Sign-In
  Future<bool> sendMagicLink(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty) {
        throw const AuthException('Please enter your email address.');
      }
      await Supabase.instance.client.auth.signInWithOtp(
        email: cleanEmail,
        emailRedirectTo: kIsWeb ? Uri.base.origin : null,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      _setFailure('Unable to send magic link. Please try again.');
    }
    return false;
  }

  /// Resends the signup confirmation email for unconfirmed accounts.
  Future<bool> resendConfirmationEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty) {
        throw const AuthException('Please enter your email address.');
      }
      await Supabase.instance.client.auth.resend(
        type: OtpType.signup,
        email: cleanEmail,
        emailRedirectTo: kIsWeb ? Uri.base.origin : null,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      _setFailure('Unable to resend confirmation email. Please try again.');
    }
    return false;
  }

  /// Completes a password recovery flow by saving the user's new password.
  Future<bool> updatePassword(String newPassword) async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (newPassword.length < 6) {
        throw const AuthException('Password must be at least 6 characters long.');
      }
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      _isPasswordRecovery = false;
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] updatePassword error: $e');
      _setFailure('Unable to update your password. Please request a new reset link.');
    }
    return false;
  }

  /// Permanently deletes the signed-in user's account, listings, chats,
  /// profile, and stored images (Apple App Store 5.1.1(v) & Google Play).
  Future<bool> deleteAccount({
    List<String> listingImageUrls = const [],
  }) async {
    final userId = _currentProfile?.id ??
        Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      _setFailure('You must be signed in to delete your account.');
      return false;
    }

    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      // 1. Clean up storage files owned by the user first (best-effort)
      if (listingImageUrls.isNotEmpty) {
        await StorageService.deleteListingImages(listingImageUrls);
      }
      await StorageService.deleteUserAvatar(
        userId,
        avatarUrl: _currentProfile?.avatarUrl,
      );

      // 2. Call the SECURITY DEFINER RPC that deletes DB rows + auth.users
      await Supabase.instance.client.rpc('delete_own_account');

      // 3. Clear local session state
      _isPasswordRecovery = false;
      await logout();
      _isLoading = false;
      notifyListeners();
      return true;
    } on PostgrestException catch (e) {
      debugPrint('[AuthProvider] deleteAccount PostgrestException: $e');
      _setFailure(
        'Account deletion failed: ${e.message}. Please contact support@resalehub.in if this persists.',
      );
    } catch (e) {
      debugPrint('[AuthProvider] deleteAccount error: $e');
      _setFailure('Unable to delete your account right now. Please try again.');
    }
    return false;
  }

  /// Clears any stale error so a re-opened login screen starts clean.
  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  /// Production Supabase Logout
  Future<void> logout() async {
    await PushNotificationService.unregisterDeviceBeforeSignOut();
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signOut notice: $e');
    }
    await SocialAuthService.signOutGoogle();
    _currentProfile = null;
    _isLoggedIn = false;
    _isPasswordRecovery = false;
    _lastError = null;
    notifyListeners();
  }

  /// Formats raw Supabase/network auth errors into clear user-facing copy.
  static String formatAuthError(String message) {
    final lower = message.toLowerCase();
    if (message.contains('Failed to fetch') ||
        message.contains('ClientException') ||
        message.contains('SocketException')) {
      return 'Unable to reach the authentication server. Please check your internet connection or disable ad-blockers for localhost.';
    } else if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'Invalid email or password. If you don\'t have an account yet, please tap the "Sign Up" tab above.';
    } else if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return 'An account with this email already exists. Please switch to "Log In" above.';
    } else if (lower.contains('email not confirmed')) {
      return 'Please check your email inbox and confirm your account before logging in.';
    } else if (lower.contains('over_email_send_rate_limit') ||
        lower.contains('email rate limit exceeded') ||
        lower.contains('rate limit')) {
      return 'Too many emails were sent recently. Please wait a few minutes before requesting another email.';
    } else if (lower.contains('password should be at least 6')) {
      return 'Password must be at least 6 characters long.';
    }
    return message;
  }

  void _setFailure(String message) {
    _isLoading = false;
    _lastError = formatAuthError(message);
    notifyListeners();
  }

  /// Fetches profile row from PostgreSQL `profiles` table
  Future<Profile?> _fetchProfileFromSupabase(String userId) async {
    try {
      Map<String, dynamic>? row;
      try {
        row = await Supabase.instance.client
            .from('profiles')
            .select('id, full_name, email, role, phone, avatar_url, created_at')
            .eq('id', userId)
            .maybeSingle();
      } on PostgrestException {
        row = await Supabase.instance.client
            .from('profiles')
            .select('id, full_name, email, role, avatar_url, created_at')
            .eq('id', userId)
            .maybeSingle();
      }

      final currentUser = Supabase.instance.client.auth.currentUser;
      final meta = currentUser?.userMetadata ?? const <String, dynamic>{};
      final metaPhone = (meta['phone'] as String?)?.trim();
      final metaAvatar = ((meta['avatar_url'] as String?)?.trim().isNotEmpty == true
              ? (meta['avatar_url'] as String?)
              : (meta['picture'] as String?))
          ?.trim();
      final metaName = ((meta['full_name'] as String?)?.trim().isNotEmpty == true
              ? (meta['full_name'] as String?)
              : (meta['name'] as String?))
          ?.trim();

      if (row != null) {
        UserRole role = UserRole.buyer;
        final roleStr = row['role'] as String?;
        if (roleStr == 'seller') role = UserRole.seller;
        if (roleStr == 'service_provider') role = UserRole.serviceProvider;

        String? resolvedPhone = (row['phone'] as String?)?.trim();
        String? resolvedAvatar = (row['avatar_url'] as String?)?.trim();
        final backfillUpdates = <String, dynamic>{};

        if ((resolvedPhone == null || resolvedPhone.isEmpty) &&
            metaPhone != null &&
            metaPhone.isNotEmpty) {
          resolvedPhone = metaPhone;
          backfillUpdates['phone'] = metaPhone;
        }
        if ((resolvedAvatar == null || resolvedAvatar.isEmpty) &&
            metaAvatar != null &&
            metaAvatar.startsWith('https://')) {
          resolvedAvatar = metaAvatar;
          backfillUpdates['avatar_url'] = metaAvatar;
        }
        if (backfillUpdates.isNotEmpty) {
          try {
            await Supabase.instance.client
                .from('profiles')
                .update(backfillUpdates)
                .eq('id', userId);
          } catch (_) {}
        }

        // Best-effort: column only exists after the admin migration is applied.
        var isAdmin = false;
        try {
          final adminRow = await Supabase.instance.client
              .from('profiles')
              .select('is_admin')
              .eq('id', userId)
              .maybeSingle();
          isAdmin = adminRow?['is_admin'] == true;
        } catch (_) {}

        return Profile(
          isAdmin: isAdmin,
          id: row['id'] as String,
          fullName: row['full_name'] as String,
          email: row['email'] as String,
          role: role,
          phone: (resolvedPhone != null && resolvedPhone.isNotEmpty)
              ? resolvedPhone
              : null,
          avatarUrl: resolvedAvatar,
          createdAt: row['created_at'] != null
              ? DateTime.tryParse(row['created_at'] as String)
              : null,
        );
      } else {
        // Auto-heal missing profile row for authenticated Supabase user
        if (currentUser != null) {
          final rawEmail = (currentUser.email ?? '').trim();
          final userEmail = rawEmail.isNotEmpty
              ? rawEmail
              : '$userId@users.noemail.resalehub.in';
          final emailPrefix = rawEmail.contains('@')
              ? rawEmail.split('@').first.trim()
              : '';
          final fullName = (metaName != null && metaName.isNotEmpty)
              ? metaName
              : (emailPrefix.isNotEmpty ? emailPrefix : 'ResaleHub Member');
          final safeAvatar =
              (metaAvatar != null && metaAvatar.startsWith('https://'))
                  ? metaAvatar
                  : null;
          await Supabase.instance.client.from('profiles').upsert({
            'id': userId,
            'full_name': fullName,
            'email': userEmail,
            'role': 'buyer',
            if (metaPhone != null && metaPhone.isNotEmpty) 'phone': metaPhone,
            if (safeAvatar != null) 'avatar_url': safeAvatar,
          });
          return Profile(
            id: userId,
            fullName: fullName,
            email: userEmail,
            role: UserRole.buyer,
            phone:
                (metaPhone != null && metaPhone.isNotEmpty) ? metaPhone : null,
            avatarUrl: safeAvatar,
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] _fetchProfileFromSupabase error: $e');
    }
    return null;
  }

  /// Shrinks [rawBytes] into a 320x320 square JPEG (~15-35 KB), uploads to
  /// `avatar-images/{userId}/avatar.jpg`, and saves the URL to `profiles`.
  Future<bool> updateAvatar(Uint8List rawBytes, [String extension = 'jpg']) async {
    final profile = _currentProfile;
    if (profile == null) {
      _lastError = 'Please sign in before updating your profile photo.';
      notifyListeners();
      return false;
    }

    _isUploadingAvatar = true;
    _lastError = null;
    notifyListeners();

    try {
      // 1. Center-crop & shrink to 320x320 JPEG (~15-35 KB, no watermark)
      final compressedBytes = await ImageProcessingService.processAvatar(rawBytes);

      // 2. Upload compressed JPEG to avatar-images/{userId}/avatar.jpg
      final url = await StorageService.uploadAvatarBytes(
        bytes: compressedBytes,
        extension: 'jpg',
        userId: profile.id,
      );

      // 3. Persist the new avatar URL in the profiles table
      await Supabase.instance.client
          .from('profiles')
          .update({'avatar_url': url})
          .eq('id', profile.id);

      _currentProfile = profile.copyWith(avatarUrl: url);
      return true;
    } on ArgumentError catch (e) {
      _lastError = e.message?.toString() ?? 'Invalid image selected.';
      return false;
    } on StorageException catch (e) {
      debugPrint('[AuthProvider] updateAvatar StorageException: $e');
      final lower = e.message.toLowerCase();
      if (lower.contains('bucket not found') ||
          lower.contains('row-level security') ||
          lower.contains('unauthorized')) {
        _lastError =
            'Avatar storage bucket permissions are not enabled yet. Please run the avatar-images SQL setup in Supabase.';
      } else {
        _lastError = 'Photo upload failed: ${e.message}';
      }
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] updateAvatar error: $e');
      _lastError = 'Unable to upload profile picture right now. Please try again.';
      return false;
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }

  static String? validateFullName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Please enter your full name.';
    if (trimmed.length < 2) return 'Full name must be at least 2 characters.';
    if (trimmed.length > 80) return 'Full name must be 80 characters or fewer.';
    return null;
  }

  /// Saves the user's full name and mobile number to `profiles`.
  Future<bool> updateProfileDetails({
    required String fullName,
    required String phone,
  }) async {
    final profile = _currentProfile;
    if (profile == null) {
      _lastError = 'Please sign in before editing your profile.';
      notifyListeners();
      return false;
    }

    final cleanName = fullName.trim();
    final cleanPhone = phone.trim();
    final err = validateFullName(cleanName) ?? validateMobileNumber(cleanPhone);
    if (err != null) {
      _lastError = err;
      notifyListeners();
      return false;
    }

    _isSavingProfile = true;
    _lastError = null;
    notifyListeners();

    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'full_name': cleanName, 'phone': cleanPhone})
          .eq('id', profile.id);

      try {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'full_name': cleanName, 'phone': cleanPhone}),
        );
      } catch (_) {}

      _currentProfile =
          profile.copyWith(fullName: cleanName, phone: cleanPhone);
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] updateProfileDetails error: $e');
      _lastError = 'Unable to save profile changes right now. Please try again.';
      return false;
    } finally {
      _isSavingProfile = false;
      notifyListeners();
    }
  }

  /// Deletes the user's profile picture from Supabase Storage to free space
  /// and resets `profiles.avatar_url` back to initials.
  Future<bool> removeAvatar() async {
    final profile = _currentProfile;
    if (profile == null) return false;

    _isUploadingAvatar = true;
    _lastError = null;
    notifyListeners();

    try {
      await StorageService.deleteUserAvatar(
        profile.id,
        avatarUrl: profile.avatarUrl,
      );

      await Supabase.instance.client
          .from('profiles')
          .update({'avatar_url': ''})
          .eq('id', profile.id);

      _currentProfile = profile.copyWith(clearAvatar: true);
      return true;
    } catch (e) {
      debugPrint('[AuthProvider] removeAvatar error: $e');
      _lastError = 'Unable to remove profile picture right now. Please try again.';
      return false;
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }
}
