import 'profile.dart';

/// Represents a single private chat message between a Buyer and a Seller.
///
/// Messages are scoped to a [threadId] which is "{listingId}_{buyerId}",
/// ensuring total privacy — no other user can see this conversation.
class TransferChatMessage {
  final String id;
  final String listingId;   // The ad_id (listing UUID or text ID)
  final String threadId;    // "{listingId}_{buyerId}" — private conversation scope
  final String senderId;
  final String senderName;
  final UserRole senderRole;
  final String message;
  final String? actionType;
  final DateTime timestamp;

  TransferChatMessage({
    required this.id,
    required this.listingId,
    required this.threadId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.message,
    this.actionType,
    required this.timestamp,
  });

  factory TransferChatMessage.fromJson(Map<String, dynamic> json) {
    return TransferChatMessage(
      id: json['id'] ?? '',
      listingId: json['ad_id'] ?? json['listing_id'] ?? '',
      threadId: json['thread_id'] ?? '',
      senderId: json['sender_id'] ?? '',
      senderName: json['sender_name'] ?? 'User',
      senderRole: UserRoleExtension.fromString(json['sender_role'] ?? 'buyer'),
      message: json['message'] ?? '',
      actionType: json['action_type'],
      timestamp: DateTime.tryParse(json['created_at'] ?? json['timestamp'] ?? '') ?? DateTime.now(),
    );
  }

  /// Generates a canonical thread ID for a private buyer-seller conversation.
  static String generateThreadId(String adId, String buyerId) => '${adId}_$buyerId';
}
