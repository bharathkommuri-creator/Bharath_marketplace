import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';
import '../models/transfer_chat.dart';

/// Supabase persistence layer for private buyer-seller chat messages.
///
/// Each conversation is scoped to a unique [threadId] = "{adId}_{buyerId}",
/// ensuring messages are only visible to the buyer and seller of that listing.
///
/// Table columns used:
///   ad_id        TEXT           — listing ID (UUID string)
///   thread_id    TEXT           — "{ad_id}_{buyer_id}" private conversation scope
///   buyer_id     UUID           — the buyer in this conversation (for RLS)
///   sender_id    UUID           — who sent this message
///   sender_name  TEXT           — display name
///   sender_role  user_role ENUM — 'buyer' | 'seller'
///   message      TEXT           — message body
///   created_at   TIMESTAMPTZ    — auto-set by Postgres DEFAULT NOW()
class ChatService {
  static final _db = Supabase.instance.client;
  static const _table = 'transfer_chats';

  // ---------------------------------------------------------------------------
  // READ: Load existing messages for a private thread
  // ---------------------------------------------------------------------------

  /// Fetches all messages in [threadId] ordered oldest-first.
  static Future<List<TransferChatMessage>> loadMessages(String threadId) async {
    try {
      final rows = await _db
          .from(_table)
          .select('id, ad_id, thread_id, buyer_id, sender_id, sender_name, sender_role, message, created_at')
          .eq('thread_id', threadId)
          .order('created_at', ascending: true);

      return rows.map(_rowToMessage).toList();
    } catch (e) {
      debugPrint('[ChatService] loadMessages error for thread $threadId: $e');
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // WRITE: Persist a new message to Supabase
  // ---------------------------------------------------------------------------

  /// Inserts a new private chat message.
  /// [threadId] = "{adId}_{buyerId}"
  /// [buyerId]  = the buyer's UUID in this conversation (for RLS)
  static Future<TransferChatMessage> insertMessage({
    required String listingId,
    required String threadId,
    required String buyerId,
    required Profile sender,
    required String message,
  }) async {
    final payload = <String, dynamic>{
      'ad_id': listingId,
      'thread_id': threadId,
      'buyer_id': buyerId.isEmpty ? null : buyerId,
      'sender_id': sender.id,
      'sender_name': sender.fullName,
      'sender_role': sender.role.dbValue,
      'message': message,
    };

    // Check if listingId is a valid UUID, and attach listing_id if so
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(listingId);
    if (isUuid) {
      payload['listing_id'] = listingId;
    }

    final row = await _db
        .from(_table)
        .insert(payload)
        .select('id, ad_id, thread_id, buyer_id, sender_id, sender_name, sender_role, message, created_at')
        .single();

    return _rowToMessage(row);
  }

  // ---------------------------------------------------------------------------
  // STREAM: Real-time live updates via Supabase Realtime
  // ---------------------------------------------------------------------------

  /// Returns a live [Stream] emitting the full updated message list
  /// every time a message is inserted in this private [threadId].
  static Stream<List<TransferChatMessage>> streamMessages(String threadId) {
    return _db
        .from(_table)
        .stream(primaryKey: ['id'])
        .eq('thread_id', threadId)
        .order('created_at', ascending: true)
        .map((rows) => rows.map(_rowToMessage).toList());
  }

  // ---------------------------------------------------------------------------
  // FETCH: Get all threads the current user participates in
  // ---------------------------------------------------------------------------

  /// Returns all distinct thread conversations for [userId] (both as buyer and as seller).
  static Future<List<Map<String, dynamic>>> getAllUserThreads({
    required String userId,
    required List<String> myListingIds,
  }) async {
    try {
      final List<Map<String, dynamic>> allRows = [];

      // 1. Threads where user is buyer or sender
      try {
        final buyerRows = await _db
            .from(_table)
            .select('thread_id, ad_id, buyer_id, sender_id, sender_name, sender_role, message, created_at')
            .or('buyer_id.eq.$userId,sender_id.eq.$userId')
            .order('created_at', ascending: false);
        allRows.addAll(List<Map<String, dynamic>>.from(buyerRows));
      } catch (e) {
        debugPrint('[ChatService] Error fetching buyer rows: $e');
      }

      // 2. Threads on listings owned by this user
      if (myListingIds.isNotEmpty) {
        try {
          final sellerRows = await _db
              .from(_table)
              .select('thread_id, ad_id, buyer_id, sender_id, sender_name, sender_role, message, created_at')
              .inFilter('ad_id', myListingIds)
              .order('created_at', ascending: false);
          allRows.addAll(List<Map<String, dynamic>>.from(sellerRows));
        } catch (e) {
          debugPrint('[ChatService] Error fetching seller rows: $e');
        }
      }

      // Deduplicate: keep only the newest message for each distinct thread_id
      final Map<String, Map<String, dynamic>> seen = {};
      for (final row in allRows) {
        final tid = row['thread_id']?.toString() ?? '';
        if (tid.isEmpty) continue;
        if (!seen.containsKey(tid)) {
          seen[tid] = row;
        }
      }
      return seen.values.toList();
    } catch (e) {
      debugPrint('[ChatService] getAllUserThreads error: $e');
      return [];
    }
  }

  /// Returns distinct thread info for a buyer (all their conversations).
  static Future<List<Map<String, dynamic>>> getBuyerThreads(String buyerId) async {
    return getAllUserThreads(userId: buyerId, myListingIds: []);
  }

  /// Returns distinct thread info for a seller (all conversations on their listings).
  static Future<List<Map<String, dynamic>>> getSellerThreads(List<String> listingIds) async {
    if (listingIds.isEmpty) return [];
    try {
      final rows = await _db
          .from(_table)
          .select('thread_id, ad_id, buyer_id, sender_id, sender_name, message, created_at')
          .inFilter('ad_id', listingIds)
          .order('created_at', ascending: false);

      final Map<String, Map<String, dynamic>> seen = {};
      for (final row in rows) {
        final tid = row['thread_id']?.toString() ?? '';
        if (tid.isEmpty) continue;
        if (!seen.containsKey(tid)) {
          seen[tid] = row;
        }
      }
      return seen.values.toList();
    } catch (e) {
      debugPrint('[ChatService] getSellerThreads error: $e');
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------------------------

  /// Permanently deletes a single message by [messageId].
  static Future<void> deleteMessage(String messageId) async {
    await _db.from(_table).delete().eq('id', messageId);
  }

  /// Permanently deletes ALL messages in a private [threadId].
  static Future<void> deleteAllMessages(String threadId) async {
    await _db.from(_table).delete().eq('thread_id', threadId);
  }

  // ---------------------------------------------------------------------------
  // Private: row → model conversion
  // ---------------------------------------------------------------------------

  static TransferChatMessage _rowToMessage(Map<String, dynamic> row) {
    return TransferChatMessage(
      id: row['id']?.toString() ?? '',
      listingId: row['ad_id']?.toString() ?? '',
      threadId: row['thread_id']?.toString() ?? '',
      senderId: row['sender_id']?.toString() ?? 'anon',
      senderName: row['sender_name']?.toString() ?? 'Unknown',
      senderRole: UserRoleExtension.fromString(row['sender_role']?.toString() ?? 'buyer'),
      message: row['message']?.toString() ?? '',
      actionType: row['action_trigger']?.toString(),
      timestamp: row['created_at'] != null
          ? DateTime.tryParse(row['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
