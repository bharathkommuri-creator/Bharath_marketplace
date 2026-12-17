import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../views/auth/auth_guard.dart';
import '../views/navigation/page_route_resolvers.dart';
import 'in_app_notification_service.dart';

/// Top-level background isolate entry point required by `firebase_messaging`.
/// The OS system tray automatically displays the `notification` payload sent by
/// `send-chat-push` on channel `resalehub_chat_messages`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kIsWeb) return;
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// Parsed chat deep-link target extracted from a tapped push notification.
class PushChatTarget {
  final String listingId;
  final String threadId;
  final String buyerId;
  final String? senderName;

  const PushChatTarget({
    required this.listingId,
    required this.threadId,
    required this.buyerId,
    this.senderName,
  });

  String get routeName {
    final qp = <String, String>{
      'id': listingId,
      if (threadId.isNotEmpty) 'threadId': threadId,
      if (buyerId.isNotEmpty) 'buyerId': buyerId,
    };
    return Uri(path: '/chat', queryParameters: qp).toString();
  }
}

/// Manages native Android & iOS push notifications via Firebase Cloud Messaging
/// (FCM HTTP v1) while remaining a strict zero-overhead no-op on Flutter Web
/// and in unit/widget test environments without Firebase configuration.
class PushNotificationService {
  PushNotificationService._();

  static const String channelId = 'resalehub_chat_messages';
  static const String channelName = 'Chat Messages';
  static const String channelDescription =
      'Notifications for new buyer and seller chat messages';
  static const String _prefNotifKey = 'notifications_enabled';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static bool _firebaseReady = false;
  static bool _isRegistering = false;
  static String? _registeredForUserId;
  static String? _lastKnownToken;
  static PushChatTarget? _pendingTapTarget;
  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;

  /// True strictly on native Android / iOS (never on Web or desktop test hosts).
  static bool get isSupportedMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static String? get _platformName {
    if (kIsWeb) return null;
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return null;
  }

  // ---------------------------------------------------------------------------
  // Pure Payload Parser (Unit Tested)
  // ---------------------------------------------------------------------------

  /// Parses an FCM `message.data` map into a [PushChatTarget], or returns `null`
  /// when the payload is missing required identifiers or is not a chat push.
  static PushChatTarget? parseChatTapPayload(Map<String, dynamic>? rawData) {
    if (rawData == null || rawData.isEmpty) return null;

    final rawType = (rawData['type']?.toString() ?? '').trim().toLowerCase();
    if (rawType.isNotEmpty && rawType != 'chat_message') {
      return null;
    }

    String listingId =
        (rawData['listing_id'] ?? rawData['ad_id'] ?? '').toString().trim();
    String threadId = (rawData['thread_id'] ?? '').toString().trim();
    String buyerId = (rawData['buyer_id'] ?? '').toString().trim();
    final senderName = (rawData['sender_name'] ?? '').toString().trim();

    // Recover listingId / buyerId from "{listingId}_{buyerId}" if omitted
    if (threadId.contains('_')) {
      final sepIdx = threadId.indexOf('_');
      final left = threadId.substring(0, sepIdx).trim();
      final right = threadId.substring(sepIdx + 1).trim();
      if (listingId.isEmpty && left.isNotEmpty) {
        listingId = left;
      }
      if (buyerId.isEmpty && right.isNotEmpty) {
        buyerId = right;
      }
    }

    if (listingId.isEmpty) return null;

    if (threadId.isEmpty && buyerId.isNotEmpty) {
      threadId = '${listingId}_$buyerId';
    }

    return PushChatTarget(
      listingId: listingId,
      threadId: threadId,
      buyerId: buyerId,
      senderName: senderName.isEmpty ? null : senderName,
    );
  }

  // ---------------------------------------------------------------------------
  // Startup Initialization (Safe before & after google-services.json exists)
  // ---------------------------------------------------------------------------

  static Future<void> initialize() async {
    if (kIsWeb || !isSupportedMobilePlatform || _initialized) return;
    _initialized = true;

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (e) {
      // Expected until android/app/google-services.json (or iOS plist) is added.
      _firebaseReady = false;
      debugPrint('[PushNotificationService] Firebase config not active yet: $e');
      return;
    }

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Foreground alerts are already handled by ResaleHub's InAppNotificationService
      // overlay banner, so suppress duplicate foreground OS banners on iOS too.
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );
    } catch (e) {
      debugPrint('[PushNotificationService] Messaging setup notice: $e');
    }

    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _localNotifications.initialize(initSettings);

      const channel = AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    } catch (e) {
      debugPrint('[PushNotificationService] Local channel setup notice: $e');
    }

    try {
      // 1. Taps when app was running in background
      _openedAppSub?.cancel();
      _openedAppSub =
          FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageTap);

      // 2. Cold-start tap when app was terminated
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        final parsed = parseChatTapPayload(initialMessage.data);
        if (parsed != null) {
          _pendingTapTarget = parsed;
        }
      }
    } catch (e) {
      debugPrint('[PushNotificationService] Tap listener notice: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Auth & Mute Lifecycle Hooks
  // ---------------------------------------------------------------------------

  /// Requests OS notification permission (Android 13+ / iOS), fetches the
  /// device's FCM token, upserts it into `public.user_device_tokens`, and
  /// subscribes to future token refreshes.
  static Future<void> registerDeviceForAuthenticatedUser(String userId) async {
    if (kIsWeb || !isSupportedMobilePlatform) return;
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) return;

    if (!_initialized) {
      await initialize();
    }
    if (!_firebaseReady) return;

    if (_registeredForUserId == cleanUid && _lastKnownToken != null) {
      flushPendingTapNavigation();
      return;
    }
    if (_isRegistering) return;
    _isRegistering = true;

    try {
      try {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      } catch (e) {
        debugPrint('[PushNotificationService] Permission request notice: $e');
      }

      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.trim().isNotEmpty) {
          _lastKnownToken = token.trim();
          _registeredForUserId = cleanUid;
          await _upsertTokenToSupabase(_lastKnownToken!);
        }

        _tokenRefreshSub?.cancel();
        _tokenRefreshSub =
            FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
          final trimmed = newToken.trim();
          if (trimmed.isEmpty) return;
          _lastKnownToken = trimmed;
          unawaited(_upsertTokenToSupabase(trimmed));
        });
      } catch (e) {
        debugPrint('[PushNotificationService] Token registration notice: $e');
      }
    } finally {
      _isRegistering = false;
    }

    flushPendingTapNavigation();
  }

  static Future<void> _upsertTokenToSupabase(String token) async {
    final platform = _platformName;
    if (platform == null) return;

    bool notifEnabled = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      notifEnabled = prefs.getBool(_prefNotifKey) ?? true;
    } catch (_) {}

    try {
      await Supabase.instance.client.rpc(
        'upsert_device_token',
        params: {
          'p_fcm_token': token,
          'p_platform': platform,
          'p_notifications_enabled': notifEnabled,
        },
      );
    } catch (e) {
      debugPrint('[PushNotificationService] upsert_device_token notice: $e');
    }
  }

  /// Syncs the My Account notification toggle to `public.user_device_tokens`.
  static Future<void> syncNotificationsEnabled(bool enabled) async {
    if (kIsWeb || !isSupportedMobilePlatform) return;
    try {
      if (Supabase.instance.client.auth.currentUser == null) return;
      await Supabase.instance.client.rpc(
        'set_push_notifications_enabled',
        params: {'p_enabled': enabled},
      );
    } catch (e) {
      debugPrint(
        '[PushNotificationService] set_push_notifications_enabled notice: $e',
      );
    }
  }

  /// Removes this device's FCM token from `public.user_device_tokens` BEFORE
  /// Supabase signs out so logged-out phones never receive private chat alerts.
  static Future<void> unregisterDeviceBeforeSignOut() async {
    _registeredForUserId = null;
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;

    if (kIsWeb || !isSupportedMobilePlatform || !_firebaseReady) {
      _lastKnownToken = null;
      return;
    }

    try {
      final token = _lastKnownToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await Supabase.instance.client.rpc(
          'remove_device_token',
          params: {'p_fcm_token': token.trim()},
        );
      }
    } catch (e) {
      debugPrint('[PushNotificationService] remove_device_token notice: $e');
    } finally {
      _lastKnownToken = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Tap Deep-Link Navigation
  // ---------------------------------------------------------------------------

  static void _handleRemoteMessageTap(RemoteMessage message) {
    final target = parseChatTapPayload(message.data);
    if (target == null) return;
    _pendingTapTarget = target;
    flushPendingTapNavigation();
  }

  /// Navigates to any pending tapped chat notification once the Navigator is ready.
  static void flushPendingTapNavigation() {
    final target = _pendingTapTarget;
    if (target == null) return;

    final nav = InAppNotificationService.navigatorKey.currentState;
    if (nav == null) return;

    _pendingTapTarget = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeNav = InAppNotificationService.navigatorKey.currentState;
      if (activeNav == null) return;
      activeNav.push(
        MaterialPageRoute(
          settings: RouteSettings(name: target.routeName),
          builder: (_) => AuthGuard(
            child: ChatPageResolver(
              listingId: target.listingId,
              threadId: target.threadId,
              buyerId: target.buyerId,
              otherUserName: target.senderName,
            ),
          ),
        ),
      );
    });
  }
}
