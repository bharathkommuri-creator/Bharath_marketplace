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
        contentType: 'image/$safeExt',
        upsert: false,
      ),
    );

    final publicUrl = _storage.from(_bucket).getPublicUrl(storagePath);
    debugPrint('[StorageService] Uploaded listing image: $publicUrl');
    return publicUrl;
  }

  /// Uploads a user profile picture to the `avatar-images` bucket.
  /// Overwrites any existing avatar for the same [userId] (upsert).
  static Future<String> uploadAvatarBytes({
    required Uint8List bytes,
    required String extension,
    required String userId,
  }) async {
    final ext = extension.replaceAll('.', '').toLowerCase();
    final allowedExts = {'jpg', 'jpeg', 'png', 'webp'};
    final safeExt = allowedExts.contains(ext) ? ext : 'jpg';

    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      throw ArgumentError('Profile picture must be smaller than 5MB.');
    }

    // Use a deterministic path so we overwrite the previous avatar
    final storagePath = '$userId/avatar.$safeExt';

    await _storage.from(_avatarBucket).uploadBinary(
      storagePath,
      bytes,
      fileOptions: FileOptions(
        contentType: 'image/$safeExt',
        upsert: true,
      ),
    );

    // Append a cache-busting timestamp to ensure the new image is loaded fresh
    final publicUrl = _storage.from(_avatarBucket).getPublicUrl(storagePath);
    final bustedUrl = '$publicUrl?t=${DateTime.now().millisecondsSinceEpoch}';
    debugPrint('[StorageService] Uploaded avatar: $bustedUrl');
    return bustedUrl;
  }

  /// Deletes a listing image from storage by its full URL.
  /// Silently ignores errors (image may have already been deleted).
  static Future<void> deleteListingImage(String publicUrl) async {
    try {
      final uri = Uri.tryParse(publicUrl);
      if (uri == null) return;

      final pathSegments = uri.pathSegments;
      final bucketIndex = pathSegments.indexOf(_bucket);
      if (bucketIndex == -1 || bucketIndex + 1 >= pathSegments.length) return;

      final storagePath = pathSegments.sublist(bucketIndex + 1).join('/');
      await _storage.from(_bucket).remove([storagePath]);
    } catch (e) {
      debugPrint('[StorageService] deleteListingImage notice: $e');
    }
  }
}
