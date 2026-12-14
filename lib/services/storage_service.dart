import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Handles file uploads to Supabase Storage.
///
/// Buckets:
/// - `listing-images`  (Public): stores listing photos
/// - `avatar-images`   (Public): stores user profile pictures
class StorageService {
  static final _storage = Supabase.instance.client.storage;
  static const _listingBucket = 'listing-images';
  static const _avatarBucket = 'avatar-images';
  // backward compat alias
  static const _bucket = _listingBucket;
  static const _uuid = Uuid();

  static String _mimeTypeForExt(String safeExt) {
    switch (safeExt) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  /// Uploads image bytes to Supabase Storage (Cross-Platform: Web, Mobile, Desktop).
  ///
  /// Files are stored as `{userId}/{uuid}.jpg` for ownership isolation.
  /// Throws [StorageException] or [ArgumentError] on failure.
  static Future<String> uploadListingImageBytes({
    required Uint8List bytes,
    required String extension,
    required String userId,
  }) async {
    final ext = extension.replaceAll('.', '').toLowerCase();
    final allowedExts = {'jpg', 'jpeg', 'png', 'webp'};
    final safeExt = allowedExts.contains(ext) ? ext : 'jpg';

    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      throw ArgumentError('Image must be smaller than 5MB.');
    }

    final filename = '${_uuid.v4()}.$safeExt';
    final storagePath = '$userId/$filename';

    await _storage.from(_bucket).uploadBinary(
      storagePath,
      bytes,
      fileOptions: FileOptions(
        contentType: _mimeTypeForExt(safeExt),
        upsert: false,
      ),
    );

    final publicUrl = _storage.from(_bucket).getPublicUrl(storagePath);
    debugPrint('[StorageService] Uploaded listing image: $publicUrl');
    return publicUrl;
  }

  /// Uploads a user profile picture to the `avatar-images` bucket.
  /// Overwrites any existing avatar for the same [userId] (upsert) and removes
  /// stale sibling extensions so each user keeps only one tiny file in Storage.
  static Future<String> uploadAvatarBytes({
    required Uint8List bytes,
    required String extension,
    required String userId,
  }) async {
    final ext = extension.replaceAll('.', '').toLowerCase();
    final allowedExts = {'jpg', 'jpeg', 'png', 'webp'};
    final safeExt = allowedExts.contains(ext) ? ext : 'jpg';

    if (bytes.lengthInBytes > 1024 * 1024) {
      throw ArgumentError('Compressed profile picture must be smaller than 1MB.');
    }

    // Use a deterministic path so we overwrite the previous avatar
    final storagePath = '$userId/avatar.$safeExt';

    await _storage.from(_avatarBucket).uploadBinary(
      storagePath,
      bytes,
      fileOptions: FileOptions(
        contentType: _mimeTypeForExt(safeExt),
        upsert: true,
      ),
    );

    // Clean up any older avatar files with different extensions (best-effort)
    final staleSiblings = <String>{
      '$userId/avatar.jpg',
      '$userId/avatar.jpeg',
      '$userId/avatar.png',
      '$userId/avatar.webp',
    }..remove(storagePath);
    try {
      await _storage.from(_avatarBucket).remove(staleSiblings.toList());
    } catch (_) {}

    // Append a cache-busting timestamp to ensure the new image is loaded fresh
    final publicUrl = _storage.from(_avatarBucket).getPublicUrl(storagePath);
    final bustedUrl = '$publicUrl?t=${DateTime.now().millisecondsSinceEpoch}';
    debugPrint('[StorageService] Uploaded avatar (${bytes.lengthInBytes} B): $bustedUrl');
    return bustedUrl;
  }

  /// Returns `true` when [publicUrl] points to an object inside `listing-images`.
  static bool isManagedListingImageUrl(String publicUrl) {
    return _extractListingStoragePath(publicUrl) != null;
  }

  static String? _extractListingStoragePath(String publicUrl) {
    final trimmed = publicUrl.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final pathSegments = uri.pathSegments;
    final bucketIndex = pathSegments.indexOf(_bucket);
    if (bucketIndex == -1 || bucketIndex + 1 >= pathSegments.length) {
      return null;
    }
    return pathSegments.sublist(bucketIndex + 1).join('/');
  }

  /// Deletes a listing image from storage by its full URL.
  /// Silently ignores errors (image may have already been deleted).
  static Future<void> deleteListingImage(String publicUrl) async {
    await deleteListingImages([publicUrl]);
  }

  /// Deletes multiple listing images from Supabase Storage in a single batch.
  /// Non-Supabase / fallback stock URLs are safely ignored.
  static Future<void> deleteListingImages(Iterable<String> publicUrls) async {
    try {
      final paths = <String>{};
      for (final url in publicUrls) {
        final storagePath = _extractListingStoragePath(url);
        if (storagePath != null && storagePath.isNotEmpty) {
          paths.add(storagePath);
        }
      }
      if (paths.isEmpty) return;
      await _storage.from(_bucket).remove(paths.toList());
      debugPrint('[StorageService] Removed ${paths.length} listing image(s).');
    } catch (e) {
      debugPrint('[StorageService] deleteListingImages notice: $e');
    }
  }

  /// Deletes a user's avatar image(s) from the `avatar-images` bucket.
  /// Silently ignores errors (e.g. if the user never uploaded an avatar).
  static Future<void> deleteUserAvatar(
    String userId, {
    String? avatarUrl,
  }) async {
    try {
      final paths = <String>{
        '$userId/avatar.jpg',
        '$userId/avatar.jpeg',
        '$userId/avatar.png',
        '$userId/avatar.webp',
      };
      if (avatarUrl != null && avatarUrl.trim().isNotEmpty) {
        final uri = Uri.tryParse(avatarUrl.trim());
        if (uri != null) {
          final segments = uri.pathSegments;
          final idx = segments.indexOf(_avatarBucket);
          if (idx != -1 && idx + 1 < segments.length) {
            paths.add(segments.sublist(idx + 1).join('/'));
          }
        }
      }
      await _storage.from(_avatarBucket).remove(paths.toList());
      debugPrint('[StorageService] Cleaned up avatar for user $userId.');
    } catch (e) {
      debugPrint('[StorageService] deleteUserAvatar notice: $e');
    }
  }
}
