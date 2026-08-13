import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Handles file uploads to Supabase Storage.
///
/// Bucket: `listing-images` (created in Supabase Dashboard
/// under Storage → New Bucket, set to Public).
class StorageService {
  static final _storage = Supabase.instance.client.storage;
  static const _bucket = 'listing-images';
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

    // Limit file size to 5MB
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
    debugPrint('[StorageService] Uploaded: $publicUrl');
    return publicUrl;
  }

  /// Deletes a listing image from storage by its full URL.
  /// Silently ignores errors (image may have already been deleted).
  static Future<void> deleteListingImage(String publicUrl) async {
    try {
      final uri = Uri.tryParse(publicUrl);
      if (uri == null) return;

      // Extract the storage path after /object/public/{bucket}/
      final pathSegments = uri.pathSegments;
      final bucketIndex = pathSegments.indexOf(_bucket);
      if (bucketIndex == -1 || bucketIndex + 1 >= pathSegments.length) return;

      final storagePath =
          pathSegments.sublist(bucketIndex + 1).join('/');
      await _storage.from(_bucket).remove([storagePath]);
    } catch (e) {
      debugPrint('[StorageService] deleteListingImage notice: $e');
    }
  }
}
