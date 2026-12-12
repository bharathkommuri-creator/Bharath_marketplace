import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:resale_marketplace/models/booking.dart';
import 'package:resale_marketplace/models/profile.dart';
import 'package:resale_marketplace/models/resale_listing.dart';
import 'package:resale_marketplace/providers/auth_provider.dart';
import 'package:resale_marketplace/providers/marketplace_provider.dart';
import 'package:resale_marketplace/providers/transfer_provider.dart';
import 'package:resale_marketplace/services/image_processing_service.dart';
import 'package:resale_marketplace/services/mock_data_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TC-LIST: MarketplaceProvider Unit Tests', () {
    late MarketplaceProvider marketplaceProvider;

    setUp(() {
      marketplaceProvider = MarketplaceProvider();
    });

    test('TC-LIST-004: Category & Search Filter (in-memory)', () {
      marketplaceProvider.selectCategory('Hotels');
      expect(marketplaceProvider.selectedCategory, equals('Hotels'));

      marketplaceProvider.setSearchQuery('Grand');
      expect(marketplaceProvider.searchQuery, equals('grand'));
    });

    test('TC-LIST-002: Invalid Price Validation (Resale >= Original)', () {
      expect(
        () => marketplaceProvider.createListing(
          sellerId: 'seller-123',
          sellerName: 'Test Seller',
          title: 'Test Listing',
          category: 'Hotels',
          location: 'Goa',
          eventDate: DateTime.now().add(const Duration(days: 10)),
          originalPrice: 1000,
          depositPaid: 500,
          resalePrice: 1200, // Invalid: Higher than original
          providerName: 'Test Resort',
          cancellationReason: 'Plans changed',
        ),
        throwsArgumentError,
      );
    });

    test('TC-LIST-003: Past Event Date Validation', () {
      expect(
        () => marketplaceProvider.createListing(
          sellerId: 'seller-123',
          sellerName: 'Test Seller',
          title: 'Past Event Listing',
          category: 'Hotels',
          location: 'Goa',
          eventDate: DateTime.now().subtract(const Duration(days: 2)),
          originalPrice: 1000,
          depositPaid: 500,
          resalePrice: 700,
          providerName: 'Test Resort',
          cancellationReason: 'Plans changed',
        ),
        throwsArgumentError,
      );
    });

    test('TC-LIST-005: Invalid Category Validation', () {
      expect(
        () => marketplaceProvider.createListing(
          sellerId: 'seller-123',
          sellerName: 'Test Seller',
          title: 'Category Test',
          category: 'All', // Invalid - "All" is a filter only
          location: 'Goa',
          eventDate: DateTime.now().add(const Duration(days: 10)),
          originalPrice: 1000,
          depositPaid: 500,
          resalePrice: 700,
          providerName: 'Test Resort',
          cancellationReason: 'Plans changed',
        ),
        throwsArgumentError,
      );
    });

    test('TC-LIST-006: Deposit > Original Price Validation', () {
      expect(
        () => marketplaceProvider.createListing(
          sellerId: 'seller-123',
          sellerName: 'Test Seller',
          title: 'Deposit Test',
          category: 'Hotels',
          location: 'Goa',
          eventDate: DateTime.now().add(const Duration(days: 10)),
          originalPrice: 1000,
          depositPaid: 1500, // Invalid: deposit > original
          resalePrice: 700,
          providerName: 'Test Resort',
          cancellationReason: 'Plans changed',
        ),
        throwsArgumentError,
      );
    });
  });

  group('TC-TRANSFER: TransferProvider Unit Tests', () {
    late TransferProvider transferProvider;
    late ResaleListing testListing;
    late Profile testBuyer;
    late Profile testSeller;
    late Profile testProvider;

    setUp(() {
      transferProvider = TransferProvider();

      final booking = Booking(
        id: 'b-test-1',
        title: 'Test Resort Stay',
        category: 'Hotels',
        providerId: 'provider-1',
        providerName: 'Grand Resort',
        originalBuyerId: 'seller-1',
        originalPrice: 1000,
        depositPaid: 500,
        eventDate: DateTime.now().add(const Duration(days: 20)),
        location: 'Goa, India',
        imageUrl: '',
        isVerified: true,
      );

      testListing = ResaleListing(
        id: 'l-test-1',
        booking: booking,
        sellerId: 'seller-1',
        sellerName: 'David Seller',
        resalePrice: 600,
        discountPercentage: 40,
        cancellationReason: 'Plans changed',
        status: ListingStatus.active,
        createdAt: DateTime.now(),
      );

      testBuyer = Profile(
        id: 'buyer-1',
        email: 'buyer@test.com',
        fullName: 'Alice Buyer',
        role: UserRole.buyer,
      );

      testSeller = Profile(
        id: 'seller-1',
        email: 'seller@test.com',
        fullName: 'David Seller',
        role: UserRole.seller,
      );

      testProvider = Profile(
        id: 'provider-1',
        email: 'host@resort.com',
        fullName: 'Grand Resort Host',
        role: UserRole.serviceProvider,
      );
    });

    test('TC-TRANS-001: Initial step is listed', () {
      expect(transferProvider.getStep(testListing), equals(TransferStep.listed));
    });

    test('TC-TRANS-002: Buyer claims slot successfully', () {
      transferProvider.claimSlot(testListing, testBuyer);
      expect(transferProvider.getStep(testListing), equals(TransferStep.claimed));
    });

    test('TC-TRANS-003: Seller cannot claim own listing', () {
      expect(
        () => transferProvider.claimSlot(testListing, testSeller),
        throwsA(isA<UnimplementedError>()),
      );
    });

    test('TC-TRANS-004: Full 3-party transfer workflow', () {
      // Step 1: Claim
      transferProvider.claimSlot(testListing, testBuyer);
      expect(transferProvider.getStep(testListing), equals(TransferStep.claimed));

      // Step 2: Provider Approve
      transferProvider.providerApprove(testListing, testProvider);
      expect(transferProvider.getStep(testListing), equals(TransferStep.providerVerified));

      // Step 3: Complete Transfer
      transferProvider.completeTransfer(testListing, testSeller);
      expect(transferProvider.getStep(testListing), equals(TransferStep.completed));
    });

    test('TC-TRANS-005: Unauthorized provider cannot approve', () {
      transferProvider.claimSlot(testListing, testBuyer);
      final wrongProvider = Profile(
        id: 'provider-wrong',
        email: 'fake@fake.com',
        fullName: 'Fake Provider',
        role: UserRole.serviceProvider,
      );
      expect(
        () => transferProvider.providerApprove(testListing, wrongProvider),
        throwsA(isA<UnimplementedError>()),
      );
    });

    test('TC-TRANS-006: Unauthorized seller cannot complete transfer', () {
      transferProvider.claimSlot(testListing, testBuyer);
      transferProvider.providerApprove(testListing, testProvider);
      final wrongSeller = Profile(
        id: 'seller-wrong',
        email: 'wrong@seller.com',
        fullName: 'Wrong Seller',
        role: UserRole.seller,
      );
      expect(
        () => transferProvider.completeTransfer(testListing, wrongSeller),
        throwsA(isA<UnimplementedError>()),
      );
    });
  });

  group('TC-DATA: MockDataService & Model Tests', () {
    test('TC-DATA-001: Initial listings have valid discounts and pricing', () {
      final listings = MockDataService.getInitialListings();
      expect(listings, isNotEmpty);
      for (final l in listings) {
        expect(l.resalePrice, lessThan(l.booking.originalPrice));
        expect(l.discountPercentage, greaterThan(0));
        expect(l.buyerSavings, equals(l.booking.originalPrice - l.resalePrice));
        expect(l.depositLost, equals(l.booking.depositPaid));
      }
    });

    test('TC-DATA-002: Initial chat messages are populated', () {
      final messages = MockDataService.getInitialChatMessages('b-101');
      expect(messages.length, greaterThanOrEqualTo(3));
      expect(messages.any((m) => m.senderRole == UserRole.seller), isTrue);
      expect(messages.any((m) => m.senderRole == UserRole.serviceProvider), isTrue);
      expect(messages.any((m) => m.senderRole == UserRole.buyer), isTrue);
    });
  });

  group('TC-IMG: Multi-Photo Compression, Watermark & Fallback Tests', () {
    test('TC-IMG-001: Resizes >1280px image, watermarks bottom-right, compresses JPEG', () async {
      final rawCanvas = img.Image(width: 1920, height: 1440);
      img.fill(rawCanvas, color: img.ColorRgb8(230, 236, 242));
      final rawPng = Uint8List.fromList(img.encodePng(rawCanvas));

      final outBytes = await ImageProcessingService.processAndWatermark(rawPng);
      expect(outBytes.lengthInBytes, lessThanOrEqualTo(175 * 1024));

      final decodedOut = img.decodeJpg(outBytes);
      expect(decodedOut, isNotNull);
      expect(decodedOut!.width, equals(1280));
      expect(decodedOut.height, equals(960));

      // Verify bottom-right corner contains subtle plain-text watermark pixels
      // AND has NO dark high-contrast pill background (min pixel brightness > 140)
      final bg = decodedOut.getPixel(40, 40);
      bool foundSubtleWatermark = false;
      num minBrightness = 255;
      for (int y = decodedOut.height - 70; y < decodedOut.height - 6; y++) {
        for (int x = decodedOut.width - 180; x < decodedOut.width - 6; x++) {
          final p = decodedOut.getPixel(x, y);
          if (p.r < minBrightness) minBrightness = p.r;
          if ((p.r - bg.r).abs() > 6 || (p.g - bg.g).abs() > 6) {
            foundSubtleWatermark = true;
          }
        }
      }
      expect(foundSubtleWatermark, isTrue);
      expect(minBrightness, greaterThan(140));
    });

    test('TC-IMG-002: Accepts raw files up to 10 MB and rejects >10 MB', () {
      final tenMb = Uint8List(ImageProcessingService.maxRawFileSizeBytes);
      expect(() => ImageProcessingService.validateRawSize(tenMb), returnsNormally);

      final overTenMb = Uint8List(ImageProcessingService.maxRawFileSizeBytes + 1);
      expect(
        () => ImageProcessingService.validateRawSize(overTenMb),
        throwsArgumentError,
      );
    });

    test('TC-IMG-003: Booking.galleryImages preserves legacy image_url fallback', () {
      final legacy = Booking.fromJson({
        'id': 'b-legacy',
        'title': 'Legacy Hotel',
        'image_url': 'https://example.com/cover.jpg',
      });
      expect(legacy.galleryImages, equals(['https://example.com/cover.jpg']));

      final multi = Booking.fromJson({
        'id': 'b-multi',
        'title': 'Multi Photo Resort',
        'image_url': 'https://example.com/1.jpg',
        'image_urls': [
          'https://example.com/1.jpg',
          'https://example.com/2.jpg',
          'https://example.com/3.jpg',
        ],
      });
      expect(multi.galleryImages.length, equals(3));
      expect(multi.imageUrl, equals('https://example.com/1.jpg'));
    });
  });

  group('TC-AUTH: AuthProvider Error Formatting & Recovery State', () {
    test('TC-AUTH-001: Maps rate-limit and email confirmation errors cleanly', () {
      expect(
        AuthProvider.formatAuthError('over_email_send_rate_limit'),
        contains('wait a few minutes'),
      );
      expect(
        AuthProvider.formatAuthError('email rate limit exceeded'),
        contains('wait a few minutes'),
      );
      expect(
        AuthProvider.formatAuthError('Email not confirmed'),
        contains('confirm your account'),
      );
      expect(
        AuthProvider.formatAuthError('Invalid login credentials'),
        contains('Invalid email or password'),
      );
    });

    test('TC-AUTH-002: AuthProvider starts outside password recovery mode', () {
      final auth = AuthProvider();
      expect(auth.isLoggedIn, isFalse);
      expect(auth.isPasswordRecovery, isFalse);
      auth.dispose();
    });
  });
}
