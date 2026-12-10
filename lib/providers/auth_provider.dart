import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/profile.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  Profile? _currentProfile;
  bool _isLoggedIn = false;
  bool _isLoading = false;
  bool _isUploadingAvatar = false;
  bool _isPasswordRecovery = false;
  String? _lastError;
  StreamSubscription<AuthState>? _authSub;

  Profile? get currentProfile => _currentProfile;
  UserRole get currentRole => _currentProfile?.role ?? UserRole.buyer;
  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  bool get isUploadingAvatar => _isUploadingAvatar;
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

  /// Restores active Supabase Auth session on app launch
  Future<void> _initSupabaseSession() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        final profile = await _fetchProfileFromSupabase(session.user.id);

        if (profile != null) {
          _currentProfile = profile;
          _isLoggedIn = true;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] Supabase session init notice: $e');
    }
  }

  /// Production Supabase Signup
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? businessName,
  }) async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    if (role != UserRole.buyer) {
      _setFailure('New accounts must be registered as buyers.');
      return false;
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
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signOut notice: $e');
    }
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
      final row = await Supabase.instance.client
          .from('profiles')
          .select('id, full_name, email, role, avatar_url, created_at')
          .eq('id', userId)
          .maybeSingle();

      if (row != null) {
        UserRole role = UserRole.buyer;
        final roleStr = row['role'] as String?;
        if (roleStr == 'seller') role = UserRole.seller;
        if (roleStr == 'service_provider') role = UserRole.serviceProvider;

        return Profile(
          id: row['id'] as String,
          fullName: row['full_name'] as String,
          email: row['email'] as String,
          role: role,
          avatarUrl: row['avatar_url'] as String?,
          createdAt: row['created_at'] != null
              ? DateTime.tryParse(row['created_at'] as String)
              : null,
        );
      } else {
        // Auto-heal missing profile row for authenticated Supabase user
        final currentUser = Supabase.instance.client.auth.currentUser;
        if (currentUser != null) {
          final userEmail = currentUser.email ?? 'user@resalehub.com';
          final fullName = (currentUser.userMetadata?['full_name'] as String?) ??
              userEmail.split('@').first;
          await Supabase.instance.client.from('profiles').upsert({
            'id': userId,
            'full_name': fullName,
            'email': userEmail,
            'role': 'buyer',
          });
          return Profile(
            id: userId,
            fullName: fullName,
            email: userEmail,
            role: UserRole.buyer,
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] _fetchProfileFromSupabase error: $e');
    }
    return null;
  }

  /// Uploads a new profile picture and saves the URL to Supabase.
  Future<void> updateAvatar(Uint8List bytes, String extension) async {
    final profile = _currentProfile;
    if (profile == null) return;

    _isUploadingAvatar = true;
    notifyListeners();

    try {
      final url = await StorageService.uploadAvatarBytes(
        bytes: bytes,
        extension: extension,
        userId: profile.id,
      );

      // Persist the new avatar URL in the profiles table
      await Supabase.instance.client
          .from('profiles')
          .update({'avatar_url': url})
          .eq('id', profile.id);

      _currentProfile = profile.copyWith(avatarUrl: url);
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthProvider] updateAvatar error: $e');
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }
}
