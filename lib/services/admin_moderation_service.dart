import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One row of the moderation reports queue (`admin_get_reports`).
class AdminReportItem {
  final String reportId;
  final String listingId;
  final String listingTitle;
  final String location;
  final double resalePrice;
  final DateTime? eventDate;
  final String sellerId;
  final String sellerName;
  final bool isRemoved;
  final bool isVerified;
  final String reporterName;
  final String reason;
  final String details;
  final String status;
  final String adminNotes;
  final DateTime? createdAt;

  const AdminReportItem({
    required this.reportId,
    required this.listingId,
    required this.listingTitle,
    required this.location,
    required this.resalePrice,
    required this.eventDate,
    required this.sellerId,
    required this.sellerName,
    required this.isRemoved,
    required this.isVerified,
    required this.reporterName,
    required this.reason,
    required this.details,
    required this.status,
    required this.adminNotes,
    required this.createdAt,
  });

  factory AdminReportItem.fromJson(Map<String, dynamic> j) => AdminReportItem(
        reportId: j['report_id']?.toString() ?? '',
        listingId: j['listing_id']?.toString() ?? '',
        listingTitle: j['listing_title']?.toString() ?? '',
        location: j['listing_location']?.toString() ?? '',
        resalePrice: (j['resale_price'] as num?)?.toDouble() ?? 0,
        eventDate: DateTime.tryParse(j['event_date']?.toString() ?? ''),
        sellerId: j['seller_id']?.toString() ?? '',
        sellerName: j['seller_name']?.toString() ?? 'Unknown',
        isRemoved: j['is_removed'] == true,
        isVerified: j['is_verified'] == true,
        reporterName: j['reporter_name']?.toString() ?? 'Unknown',
        reason: j['reason']?.toString() ?? '',
        details: j['details']?.toString() ?? '',
        status: j['report_status']?.toString() ?? 'open',
        adminNotes: j['admin_notes']?.toString() ?? '',
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
      );
}

/// One row of the listings review table (`admin_get_listings`).
class AdminListingItem {
  final String listingId;
  final String title;
  final String location;
  final DateTime? eventDate;
  final double resalePrice;
  final String sellerId;
  final String sellerName;
  final bool isVerified;
  final bool isRemoved;
  final String removedReason;
  final int openReportCount;
  final DateTime? createdAt;

  const AdminListingItem({
    required this.listingId,
    required this.title,
    required this.location,
    required this.eventDate,
    required this.resalePrice,
    required this.sellerId,
    required this.sellerName,
    required this.isVerified,
    required this.isRemoved,
    required this.removedReason,
    required this.openReportCount,
    required this.createdAt,
  });

  factory AdminListingItem.fromJson(Map<String, dynamic> j) => AdminListingItem(
        listingId: j['listing_id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        location: j['location']?.toString() ?? '',
        eventDate: DateTime.tryParse(j['event_date']?.toString() ?? ''),
        resalePrice: (j['resale_price'] as num?)?.toDouble() ?? 0,
        sellerId: j['seller_id']?.toString() ?? '',
        sellerName: j['seller_name']?.toString() ?? 'Unknown',
        isVerified: j['is_verified'] == true,
        isRemoved: j['is_removed'] == true,
        removedReason: j['removed_reason']?.toString() ?? '',
        openReportCount: (j['open_report_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
      );

  AdminListingItem copyWith({bool? isVerified, bool? isRemoved}) =>
      AdminListingItem(
        listingId: listingId,
        title: title,
        location: location,
        eventDate: eventDate,
        resalePrice: resalePrice,
        sellerId: sellerId,
        sellerName: sellerName,
        isVerified: isVerified ?? this.isVerified,
        isRemoved: isRemoved ?? this.isRemoved,
        removedReason: removedReason,
        openReportCount: openReportCount,
        createdAt: createdAt,
      );
}

/// Thin wrapper over the admin-only moderation RPCs. All privilege checks are
/// enforced in the database; callers must additionally gate on `isAdmin`.
class AdminModerationService {
  static SupabaseClient get _db => Supabase.instance.client;

  static String friendlyError(Object e) {
    final msg = e is PostgrestException ? e.message : e.toString();
    if (msg.contains('Admin privileges required')) {
      return 'Admin privileges required.';
    }
    if (msg.contains('does not exist') || msg.contains('PGRST202')) {
      return 'Moderation setup is incomplete. Run the admin SQL migration in Supabase.';
    }
    debugPrint('[AdminModerationService] $e');
    return 'Something went wrong. Please try again.';
  }

  static Future<List<AdminReportItem>> getReports({String status = 'open'}) async {
    final raw = await _db.rpc('admin_get_reports', params: {'p_status': status});
    return (raw as List)
        .map((e) => AdminReportItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> moderateReport({
    required String reportId,
    required String action,
    String? adminNotes,
  }) async {
    await _db.rpc('admin_moderate_report', params: {
      'p_report_id': reportId,
      'p_action': action,
      'p_admin_notes': (adminNotes?.trim().isEmpty ?? true) ? null : adminNotes!.trim(),
    });
  }

  static Future<List<AdminListingItem>> getListings({
    String search = '',
    bool onlyRemoved = false,
  }) async {
    final raw = await _db.rpc('admin_get_listings', params: {
      'p_search': search.trim(),
      'p_only_removed': onlyRemoved,
    });
    return (raw as List)
        .map((e) => AdminListingItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> setVerified(String listingId, bool verified) async {
    await _db.rpc('admin_toggle_verified', params: {
      'p_target_id': listingId,
      'p_is_verified': verified,
    });
  }

  static Future<void> setListingRemoved(
    String listingId,
    bool removed, {
    String? reason,
  }) async {
    await _db.rpc('admin_set_listing_removed', params: {
      'p_listing_id': listingId,
      'p_removed': removed,
      'p_reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
    });
  }
}
