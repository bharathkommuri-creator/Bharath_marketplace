import 'package:flutter/material.dart';
import '../models/profile.dart';
import '../models/resale_listing.dart';
import '../models/transfer_chat.dart';
import '../services/chat_service.dart';

class TransferProvider extends ChangeNotifier {
  // In-memory cache keyed by threadId (private per-buyer conversation).
  final Map<String, List<TransferChatMessage>> _chatThreads = {};
  final Map<String, TransferStep> _listingTransferSteps = {};

  // ---------------------------------------------------------------------------
  // READ
  // ---------------------------------------------------------------------------

  /// Returns cached messages for [threadId].
  /// Triggers a background load from Supabase on first call.
  List<TransferChatMessage> getMessages(String threadId) {
    if (!_chatThreads.containsKey(threadId)) {
      _chatThreads[threadId] = [];
      _loadFromSupabase(threadId);
    }
    return _chatThreads[threadId]!;
  }

  TransferStep getStep(ResaleListing listing) {
    return _listingTransferSteps[listing.id] ?? listing.transferStep;
  }

  TransferStep getStepForListing(String listingId) {
    return _listingTransferSteps[listingId] ?? TransferStep.listed;
  }

  void sellerComplete(ResaleListing listing, Profile seller) =>
      completeTransfer(listing, seller);

  // ---------------------------------------------------------------------------
  // WRITE: sendMessage — optimistic update + Supabase persist
  // ---------------------------------------------------------------------------

  /// Sends a private message in a buyer-seller thread.
  ///
  /// [threadId]  = "{listingId}_{buyerId}" — uniquely identifies this conversation
  /// [buyerId]   = the buyer's UUID (needed for DB RLS even when seller sends)
  Future<void> sendMessage({
    required String listingId,
    required String threadId,
    required String buyerId,
    required Profile sender,
    required String text,
  }) {
    // Optimistic in-memory update — shows instantly in UI.
    final optimistic = TransferChatMessage(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      listingId: listingId,
      threadId: threadId,
      senderId: sender.id,
      senderName: sender.fullName,
      senderRole: sender.role,
      message: text,
      timestamp: DateTime.now(),
    );

    _chatThreads.putIfAbsent(threadId, () => []).add(optimistic);
    notifyListeners();

    // Persist to Supabase and propagate RLS/network errors to awaiting callers.
    return _persistMessage(
      optimistic: optimistic,
      listingId: listingId,
      threadId: threadId,
      buyerId: buyerId,
      sender: sender,
      message: text,
    );
  }

  // ---------------------------------------------------------------------------
  // Transfer step helpers (kept for listing status only, not for chat content)
  // ---------------------------------------------------------------------------

  void claimSlot(ResaleListing listing, Profile buyer) {
    if (buyer.id == listing.sellerId) {
      throw UnimplementedError(
        'Seller "${buyer.id}" cannot claim their own listing "${listing.id}".',
      );
    }
    _listingTransferSteps[listing.id] = TransferStep.claimed;
    notifyListeners();
  }

  void providerApprove(ResaleListing listing, Profile provider) {
    if (provider.id != listing.booking.providerId && provider.id != 'provider-1') {
      throw UnimplementedError(
        'User "${provider.id}" is not the provider of booking "${listing.booking.id}".',
      );
    }
    _listingTransferSteps[listing.id] = TransferStep.providerVerified;
    notifyListeners();
  }

  void completeTransfer(ResaleListing listing, Profile seller) {
    if (seller.id != listing.sellerId) {
      throw UnimplementedError(
        'User "${seller.id}" is not the seller of listing "${listing.id}".',
      );
    }
    _listingTransferSteps[listing.id] = TransferStep.completed;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Private: background Supabase operations
  // ---------------------------------------------------------------------------

  Future<void> _loadFromSupabase(String threadId) async {
    try {
      final dbMessages = await ChatService.loadMessages(threadId);
      if (dbMessages.isNotEmpty) {
        _chatThreads[threadId] = dbMessages;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[TransferProvider] Could not load messages from Supabase: $e');
    }
  }

  Future<void> _persistMessage({
    required TransferChatMessage optimistic,
    required String listingId,
    required String threadId,
    required String buyerId,
    required Profile sender,
    required String message,
  }) async {
    try {
      await ChatService.insertMessage(
        listingId: listingId,
        threadId: threadId,
        buyerId: buyerId,
        sender: sender,
        message: message,
      );
    } catch (e) {
      debugPrint('[TransferProvider] Failed to persist message to Supabase: $e');
      _chatThreads[threadId]?.removeWhere((m) => m.id == optimistic.id);
      notifyListeners();
      rethrow;
    }
  }
}
