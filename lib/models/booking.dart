class Booking {
  final String id;
  final String title;
  final String category; // Hotels, Venues, Photography, Catering, Gyms, Events
  final String providerId;
  final String providerName;
  final String originalBuyerId;
  final double originalPrice;
  final double depositPaid;
  final DateTime eventDate;
  final String location;
  final String imageUrl;
  final List<String> imageUrls;
  final bool isVerified;
  final String providerPhone;
  final String description;
  final String mapUrl;

  Booking({
    required this.id,
    required this.title,
    required this.category,
    required this.providerId,
    required this.providerName,
    required this.originalBuyerId,
    required this.originalPrice,
    required this.depositPaid,
    required this.eventDate,
    required this.location,
    required this.imageUrl,
    this.imageUrls = const [],
    this.isVerified = true,
    this.providerPhone = '',
    this.description = '',
    this.mapUrl = '',
  });

  /// Ordered photo list for carousels; falls back gracefully to [imageUrl]
  /// for legacy listings that only populated `image_url`.
  List<String> get galleryImages {
    final valid = imageUrls
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toList(growable: false);
    if (valid.isNotEmpty) return valid;
    if (imageUrl.trim().isNotEmpty) return [imageUrl.trim()];
    return const [
      'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&auto=format&fit=crop&q=80',
    ];
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    final rawList = json['image_urls'];
    final parsedUrls = rawList is List
        ? rawList
            .map((e) => e?.toString().trim() ?? '')
            .where((u) => u.isNotEmpty)
            .toList(growable: false)
        : const <String>[];
    final coverUrl = (json['image_url'] as String?)?.trim();
    final resolvedCover = (coverUrl != null && coverUrl.isNotEmpty)
        ? coverUrl
        : (parsedUrls.isNotEmpty
            ? parsedUrls.first
            : 'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&auto=format&fit=crop&q=80');

    return Booking(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      category: json['category'] ?? 'Hotels',
      providerId: json['provider_id'] ?? '',
      providerName: json['provider_name'] ?? 'Verified Host',
      originalBuyerId: json['original_buyer_id'] ?? '',
      originalPrice: (json['original_price'] as num?)?.toDouble() ?? 0.0,
      depositPaid: (json['deposit_paid'] as num?)?.toDouble() ?? 0.0,
      eventDate: DateTime.tryParse(json['event_date'] ?? '') ?? DateTime.now().add(const Duration(days: 14)),
      location: json['location'] ?? 'Location N/A',
      imageUrl: resolvedCover,
      imageUrls: parsedUrls,
      isVerified: json['verification_status'] == 'verified' || json['is_verified'] == true,
      providerPhone: json['provider_phone'] ?? '',
      description: json['description'] ?? '',
      mapUrl: json['map_url'] ?? json['proof_document_url'] ?? '',
    );
  }
}
