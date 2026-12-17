import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:resale_marketplace/models/booking.dart';
import 'package:resale_marketplace/models/profile.dart';
import 'package:resale_marketplace/models/resale_listing.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:resale_marketplace/config/oauth_config.dart';
import 'package:resale_marketplace/providers/auth_provider.dart';
import 'package:resale_marketplace/services/social_auth_service.dart';
import 'package:resale_marketplace/providers/block_provider.dart';
import 'package:resale_marketplace/providers/marketplace_provider.dart';
import 'package:resale_marketplace/providers/transfer_provider.dart';
import 'package:resale_marketplace/services/image_processing_service.dart';
import 'package:resale_marketplace/services/mock_data_service.dart';
import 'package:resale_marketplace/services/push_notification_service.dart';
import 'package:resale_marketplace/views/detail/widgets/report_ad_dialog.dart';
import 'package:resale_marketplace/views/feed/widgets/recently_transferred_strip.dart';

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

    test('TC-LIST-007: All 6 sort options order listings accurately', () {
      final now = DateTime(2026, 12, 14, 12, 0);
      ResaleListing makeListing({
        required String id,
        required String title,
        required double resalePrice,
        required double originalPrice,
        required int discount,
        required DateTime eventDate,
        required DateTime createdAt,
        String location = 'Hyderabad, Telangana',
      }) {
        return ResaleListing(
          id: id,
          booking: Booking(
            id: 'b-$id',
            title: title,
            category: 'Hotels',
            providerId: 'p-$id',
            providerName: 'Test Host',
            originalBuyerId: 's-$id',
            originalPrice: originalPrice,
            depositPaid: originalPrice / 2,
            eventDate: eventDate,
            location: location,
            imageUrl: '',
          ),
          sellerId: 's-$id',
          sellerName: 'Seller',
          resalePrice: resalePrice,
          discountPercentage: discount,
          createdAt: createdAt,
        );
      }

      final sample = [
        makeListing(
          id: 'a',
          title: 'Mid Price Older',
          resalePrice: 5000,
          originalPrice: 10000,
          discount: 50,
          eventDate: now.add(const Duration(days: 20)),
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        makeListing(
          id: 'b',
          title: 'Budget Resort Newest',
          resalePrice: 2500,
          originalPrice: 3000,
          discount: 17,
          eventDate: now.add(const Duration(days: 3)),
          createdAt: now.subtract(const Duration(hours: 1)),
        ),
        makeListing(
          id: 'c',
          title: 'Luxury Suite Expensive',
          resalePrice: 15000,
          originalPrice: 25000,
          discount: 40,
          eventDate: now.subtract(const Duration(days: 2)), // past date
          createdAt: now.subtract(const Duration(days: 1)),
        ),
      ];

      // 1. Date Published (newest first)
      final byDate = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.datePublished,
        now: now,
      );
      expect(byDate.map((e) => e.id).toList(), equals(['b', 'c', 'a']));

      // 2. Price: Low to High
      final byLow = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.priceLowToHigh,
        now: now,
      );
      expect(byLow.map((e) => e.id).toList(), equals(['b', 'a', 'c']));

      // 3. Price: High to Low
      final byHigh = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.priceHighToLow,
        now: now,
      );
      expect(byHigh.map((e) => e.id).toList(), equals(['c', 'a', 'b']));

      // 4. Discount: High to Low
      final byDisc = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.discountHighToLow,
        now: now,
      );
      expect(byDisc.map((e) => e.id).toList(), equals(['a', 'c', 'b']));

      // 5. Event Date: Soonest First (upcoming first, past pushed to end)
      final byEvent = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.upcomingEventDate,
        now: now,
      );
      expect(byEvent.map((e) => e.id).toList(), equals(['b', 'a', 'c']));

      // 6. Relevance (matching search query ranks first)
      final byRel = MarketplaceProvider.sortListings(
        sample,
        ListingSortOption.relevance,
        searchQuery: 'budget',
        now: now,
      );
      expect(byRel.first.id, equals('b'));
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

    test('TC-IMG-004: processAvatar center-crops to 320x320 square JPEG <= 45 KB without watermark', () async {
      final rawWide = img.Image(width: 2000, height: 1200);
      img.fill(rawWide, color: img.ColorRgb8(210, 225, 240));
      final rawPng = Uint8List.fromList(img.encodePng(rawWide));

      final avatarBytes = await ImageProcessingService.processAvatar(rawPng);
      expect(avatarBytes.lengthInBytes, lessThanOrEqualTo(45 * 1024));

      final decoded = img.decodeJpg(avatarBytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, equals(320));
      expect(decoded.height, equals(320));

      // Uniform fill should remain uniform (no bottom-right watermark applied)
      final topLeft = decoded.getPixel(20, 20);
      final bottomRight = decoded.getPixel(295, 295);
      expect((topLeft.r - bottomRight.r).abs(), lessThanOrEqualTo(2));

      final p = Profile(
        id: 'u-1',
        email: 'a@b.com',
        fullName: 'Test',
        role: UserRole.buyer,
        avatarUrl: 'https://example.com/avatar.jpg',
      );
      expect(p.copyWith(clearAvatar: true).avatarUrl, isNull);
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

    test('TC-AUTH-004: Mobile number validation and Profile phone serialization', () {
      expect(AuthProvider.validateMobileNumber(''), isNotNull);
      expect(AuthProvider.validateMobileNumber('12345'), isNotNull);
      expect(AuthProvider.validateMobileNumber('+91 98765-43210'), isNull);
      expect(AuthProvider.validateMobileNumber('(987) 654 3210'), isNull);

      final profile = Profile.fromJson({
        'id': 'u-1',
        'email': 'test@resalehub.in',
        'full_name': 'Ramesh',
        'role': 'buyer',
        'phone': '+91 98765 43210',
      });
      expect(profile.phone, equals('+91 98765 43210'));
      expect(profile.toJson()['phone'], equals('+91 98765 43210'));
      expect(profile.copyWith(phone: '9988776655').phone, equals('9988776655'));
    });

    test('TC-REPORT-001: Duplicate report detector handles 23505 constraint', () {
      expect(
        ReportAdDialog.isDuplicateReportError(
          Exception('duplicate key value violates unique constraint "listing_reports_listing_id_reporter_id_key" (23505)'),
        ),
        isTrue,
      );
      expect(
        ReportAdDialog.isDuplicateReportError(Exception('Network timeout')),
        isFalse,
      );
    });

    test('TC-AUTH-005: validateFullName, Profile.copyWith, and ResaleListing.copyWith', () {
      expect(AuthProvider.validateFullName(''), isNotNull);
      expect(AuthProvider.validateFullName('A'), isNotNull);
      expect(AuthProvider.validateFullName('Bharath Kommuri'), isNull);

      final profile = Profile(
        id: 'u-2',
        email: 'u2@resalehub.in',
        fullName: 'Old Name',
        role: UserRole.buyer,
        phone: '9876543210',
      );
      final updatedProfile = profile.copyWith(
        fullName: 'New Name',
        phone: '+91 99887 76655',
      );
      expect(updatedProfile.fullName, equals('New Name'));
      expect(updatedProfile.phone, equals('+91 99887 76655'));

      final listing = MockDataService.getInitialListings().first;
      final renamedListing = listing.copyWith(sellerName: 'New Name');
      expect(renamedListing.sellerName, equals('New Name'));
      expect(renamedListing.id, equals(listing.id));
    });
  });

  group('TC-BLOCK: BlockProvider Optimistic Filtering & Self-Block Guard', () {
    test('TC-BLOCK-001: Optimistic block updates synchronously, handles duplicate, rolls back on error, and unblocks', () async {
      final insertCompleter = Completer<void>();
      bool shouldFailNext = false;
      bool shouldDuplicateNext = false;

      final syncedSets = <Set<String>>[];
      final blockProvider = BlockProvider(
        currentUserIdFn: () => 'user-me',
        onBlockedIdsChanged: syncedSets.add,
        insertBlockFn: (blockerId, blockedId) async {
          if (shouldDuplicateNext) {
            throw Exception(
              'duplicate key value violates unique constraint "user_blocks_unique_pair" (23505)',
            );
          }
          if (shouldFailNext) {
            throw Exception('Network failure');
          }
          await insertCompleter.future;
        },
        deleteBlockFn: (_, __) async {},
      );

      // 1. Optimistic addition BEFORE DB Future resolves
      final blockFuture = blockProvider.blockUser('seller-1');
      expect(blockProvider.isBlocked('seller-1'), isTrue);
      expect(syncedSets.last.contains('seller-1'), isTrue);

      insertCompleter.complete();
      expect(await blockFuture, isTrue);
      expect(blockProvider.isBlocked('seller-1'), isTrue);

      // 2. Duplicate conflict (23505) is tolerated cleanly
      shouldDuplicateNext = true;
      expect(await blockProvider.blockUser('seller-2'), isTrue);
      expect(blockProvider.isBlocked('seller-2'), isTrue);
      shouldDuplicateNext = false;

      // 3. DB failure rolls back optimistic addition
      shouldFailNext = true;
      expect(await blockProvider.blockUser('seller-3'), isFalse);
      expect(blockProvider.isBlocked('seller-3'), isFalse);
      expect(blockProvider.lastError, isNotNull);
      shouldFailNext = false;

      // 4. Unblock removes immediately
      expect(await blockProvider.unblockUser('seller-1'), isTrue);
      expect(blockProvider.isBlocked('seller-1'), isFalse);
    });

    test('TC-BLOCK-002: Prevents self-blocking and clears state on logout / user switch', () async {
      final blockProvider = BlockProvider(
        currentUserIdFn: () => 'user-me',
        fetchBlockedIdsFn: (uid) async =>
            uid == 'user-b' ? {'seller-99'} : <String>{},
        insertBlockFn: (_, __) async {},
      );

      // Self-block must fail without mutating blockedUserIds
      final selfResult = await blockProvider.blockUser('user-me');
      expect(selfResult, isFalse);
      expect(blockProvider.isBlocked('user-me'), isFalse);
      expect(blockProvider.blockedUserIds, isEmpty);
      expect(blockProvider.lastError, contains('cannot block yourself'));

      // Valid block for user-me
      expect(await blockProvider.blockUser('seller-10'), isTrue);
      expect(blockProvider.isBlocked('seller-10'), isTrue);

      // Switching to signed-out (null) clears cached blocked IDs immediately
      blockProvider.syncAuthUser(null);
      expect(blockProvider.blockedUserIds, isEmpty);

      // Signing in as user-b loads user-b's blocked IDs without leaking user-me's
      blockProvider.syncAuthUser('user-b');
      await Future<void>.delayed(Duration.zero);
      expect(blockProvider.isBlocked('seller-10'), isFalse);
      expect(blockProvider.isBlocked('seller-99'), isTrue);
    });

    test('TC-BLOCK-003: RLS chat error detector recognizes 42501 policy rejection', () {
      expect(
        BlockProvider.isRlsBlockedChatError(
          Exception('new row violates row-level security policy (42501)'),
        ),
        isTrue,
      );
      expect(
        BlockProvider.isRlsBlockedChatError(Exception('Timeout')),
        isFalse,
      );
    });
  });

  group('TC-IST & TC-STATS: IST Auto-Expire, Profile Validation & Listing Stats', () {
    test('TC-IST-001: Yesterday IST is expired while today IST stays active until 23:59:59 IST', () {
      // 2026-12-16 23:59:59 IST == 2026-12-16 18:29:59 UTC
      final lateNightDec16Ist = DateTime.utc(2026, 12, 16, 18, 29, 59);
      expect(
        MarketplaceProvider.todayIstDateIso(now: lateNightDec16Ist),
        equals('2026-12-16'),
      );
      expect(
        MarketplaceProvider.todayIstCutoffIso(now: lateNightDec16Ist),
        equals('2026-12-16T00:00:00+05:30'),
      );

      // Yesterday (Dec 15) -> expired
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime.utc(2026, 12, 15),
          now: lateNightDec16Ist,
        ),
        isTrue,
      );
      // Today (Dec 16, both UTC DB row and local picker DateTime) -> STILL ACTIVE
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime.utc(2026, 12, 16),
          now: lateNightDec16Ist,
        ),
        isFalse,
      );
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime(2026, 12, 16),
          now: lateNightDec16Ist,
        ),
        isFalse,
      );
      // Tomorrow (Dec 17) -> active
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime.utc(2026, 12, 17),
          now: lateNightDec16Ist,
        ),
        isFalse,
      );
    });

    test('TC-IST-002: Midnight IST crossover (18:30 UTC) expires previous Indian day immediately', () {
      // 2026-12-17 00:00:00 IST == 2026-12-16 18:30:00 UTC (UTC is still Dec 16!)
      final midnightDec17Ist = DateTime.utc(2026, 12, 16, 18, 30, 0);
      expect(
        MarketplaceProvider.todayIstDateIso(now: midnightDec17Ist),
        equals('2026-12-17'),
      );

      // Dec 16 booking immediately expires at 00:00:00 IST
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime.utc(2026, 12, 16),
          now: midnightDec17Ist,
        ),
        isTrue,
      );
      // Dec 17 booking remains active
      expect(
        MarketplaceProvider.isExpiredInIst(
          DateTime.utc(2026, 12, 17),
          now: midnightDec17Ist,
        ),
        isFalse,
      );
    });

    test('TC-PROFILE-VAL-001: Edit Profile input validation enforces name bounds and phone digits', () {
      expect(AuthProvider.validateFullName('   '), isNotNull);
      expect(AuthProvider.validateFullName('K'), isNotNull);
      expect(AuthProvider.validateFullName('A' * 81), isNotNull);
      expect(AuthProvider.validateFullName('  Venkatesh Rao  '), isNull);

      expect(AuthProvider.validateMobileNumber('   '), isNotNull);
      expect(AuthProvider.validateMobileNumber('123456'), isNotNull);
      expect(AuthProvider.validateMobileNumber('1234567890123456'), isNotNull);
      expect(AuthProvider.validateMobileNumber('abc9876543210'), isNotNull);
      expect(AuthProvider.validateMobileNumber('+91 98765 43210'), isNull);
    });

    test('TC-STATS-001: ListingStats formats singular and plural view/chat labels cleanly', () {
      expect(const ListingStats(views: 0, chats: 0).viewsLabel, equals('0 views'));
      expect(const ListingStats(views: 0, chats: 0).chatsLabel, equals('0 chats'));
      expect(const ListingStats(views: 1, chats: 1).viewsLabel, equals('1 view'));
      expect(const ListingStats(views: 1, chats: 1).chatsLabel, equals('1 chat'));
      expect(const ListingStats(views: 18, chats: 4).viewsLabel, equals('18 views'));
      expect(const ListingStats(views: 18, chats: 4).chatsLabel, equals('4 chats'));
      expect(ListingStats.formatViewsLabel(-3), equals('0 views'));
      expect(ListingStats.formatChatsLabel(-1), equals('0 chats'));
    });

    test('TC-STATS-002: View tracking skips seller self-views and deduplicates per session', () {
      final sessionSet = <String>{};

      // 1. Blank listing ID -> skipped
      expect(
        MarketplaceProvider.shouldRecordListingView(
          listingId: '   ',
          sellerId: 'seller-1',
          currentUserId: 'buyer-1',
          viewedIds: sessionSet,
        ),
        isFalse,
      );

      // 2. Seller opening their own ad -> skipped & not added to session set
      expect(
        MarketplaceProvider.shouldRecordListingView(
          listingId: 'ad-101',
          sellerId: 'seller-1',
          currentUserId: 'seller-1',
          viewedIds: sessionSet,
        ),
        isFalse,
      );
      expect(sessionSet, isEmpty);

      // 3. Guest opening ad-101 -> recorded once, skipped on repeat open
      expect(
        MarketplaceProvider.shouldRecordListingView(
          listingId: 'ad-101',
          sellerId: 'seller-1',
          currentUserId: null,
          viewedIds: sessionSet,
        ),
        isTrue,
      );
      expect(
        MarketplaceProvider.shouldRecordListingView(
          listingId: 'ad-101',
          sellerId: 'seller-1',
          currentUserId: 'buyer-2',
          viewedIds: sessionSet,
        ),
        isFalse,
      );

      // 4. Different listing ad-202 -> recorded cleanly
      expect(
        MarketplaceProvider.shouldRecordListingView(
          listingId: 'ad-202',
          sellerId: 'seller-1',
          currentUserId: 'buyer-2',
          viewedIds: sessionSet,
        ),
        isTrue,
      );
    });
  });

  group('TC-ADMIN: Profile.isAdmin parsing', () {
    test('TC-ADMIN-003: isAdmin defaults to false when absent or null', () {
      final base = {'id': 'u1', 'email': 'a@b.in', 'full_name': 'A', 'role': 'buyer'};
      expect(Profile.fromJson(base).isAdmin, isFalse);
      expect(Profile.fromJson({...base, 'is_admin': null}).isAdmin, isFalse);
      expect(Profile.fromJson({...base, 'is_admin': true}).isAdmin, isTrue);
      expect(Profile.fromJson({...base, 'is_admin': true}).copyWith(fullName: 'B').isAdmin, isTrue);
      expect(Profile.fromJson({...base, 'is_admin': true}).toJson().containsKey('is_admin'), isFalse);
    });
  });

  group('TC-EXIT: Exit Reason Mapping & Anonymized Transferred Deals', () {
    test('TC-EXIT-001: Transfer & Delete exit reasons map to canonical analytics codes and trim notes', () {
      // Transfer modal reasons
      expect(
        MarketplaceProvider.normalizeTransferExitReason('transferred_on_resalehub'),
        equals('transferred_on_resalehub'),
      );
      expect(
        MarketplaceProvider.normalizeTransferExitReason('transferred_outside'),
        equals('transferred_outside'),
      );
      expect(
        MarketplaceProvider.normalizeTransferExitReason('unknown_value'),
        equals('transferred_on_resalehub'),
      );

      // Delete modal reasons (current + legacy aliases)
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('host_refunded_or_rescheduled'),
        equals('host_refunded_or_rescheduled'),
      );
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('provider_refunded'),
        equals('host_refunded_or_rescheduled'),
      );
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('decided_to_use'),
        equals('decided_to_use'),
      );
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('plans_changed'),
        equals('decided_to_use'),
      );
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('transferred_elsewhere'),
        equals('transferred_outside'),
      );
      expect(
        MarketplaceProvider.normalizeDeleteExitReason('other'),
        equals('other'),
      );

      // Note sanitization
      expect(MarketplaceProvider.sanitizeExitNote('   '), isNull);
      expect(MarketplaceProvider.sanitizeExitNote(null), isNull);
      expect(
        MarketplaceProvider.sanitizeExitNote('  Smooth handover!  '),
        equals('Smooth handover!'),
      );
      expect(
        MarketplaceProvider.sanitizeExitNote('x' * 250, maxChars: 200)!.length,
        equals(200),
      );
    });

    test('TC-EXIT-002: RecentTransferredDeal computes anonymized savings & discount percentage accurately', () {
      final calc = RecentTransferredDeal.computeSavings(
        originalPrice: 33000,
        resalePrice: 19000,
      );
      expect(calc.savingsAmount, equals(14000));
      expect(calc.discountPercent, equals(42));

      // Guard invalid or non-discounted pricing
      final invalid = RecentTransferredDeal.computeSavings(
        originalPrice: 10000,
        resalePrice: 12000,
      );
      expect(invalid.savingsAmount, equals(0));
      expect(invalid.discountPercent, equals(0));

      final deal = RecentTransferredDeal.fromJson({
        'category': 'Hotels',
        'city': 'Goa',
        'original_price': 33000,
        'resale_price': 19000,
        'transferred_at': '2026-12-14T10:00:00Z',
      });
      expect(deal.category, equals('Hotels'));
      expect(deal.city, equals('Goa'));
      expect(deal.savingsAmount, equals(14000));
      expect(deal.discountPercent, equals(42));

      final refNow = DateTime.utc(2026, 12, 16, 10, 0, 0);
      expect(
        RecentlyTransferredStrip.formatRelativeAge(deal.transferredAt, now: refNow),
        equals('2d ago'),
      );
    });

    test('TC-EXIT-003: ResaleListing preserves isTransferred across fromJson and copyWith', () {
      final base = MockDataService.getInitialListings().first;
      expect(base.isTransferred, isFalse);

      final closed = base.copyWith(
        isTransferred: true,
        transferredAt: DateTime.utc(2026, 12, 16),
      );
      expect(closed.isTransferred, isTrue);
      expect(closed.transferredAt, isNotNull);
    });
  });

  group('TC-SOCIAL: Google / Apple sign-in helpers', () {
    test('TC-SOCIAL-001: Apple nonce is random, URL-safe, and SHA-256 hashing is correct', () {
      final a = SocialAuthService.generateRawNonce();
      final b = SocialAuthService.generateRawNonce();
      expect(a.length, equals(32));
      expect(a, isNot(equals(b)));
      expect(RegExp(r'^[0-9A-Za-z\-._]+$').hasMatch(a), isTrue);
      // Known SHA-256 vector for "abc"
      expect(
        SocialAuthService.sha256OfString('abc'),
        equals('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'),
      );
    });

    test('TC-SOCIAL-002: Apple first-login name is combined cleanly or null when empty', () {
      expect(SocialAuthService.combineAppleName('Ravi', 'Kumar'), equals('Ravi Kumar'));
      expect(SocialAuthService.combineAppleName('  Ravi ', null), equals('Ravi'));
      expect(SocialAuthService.combineAppleName(null, ' Kumar'), equals('Kumar'));
      expect(SocialAuthService.combineAppleName('', '  '), isNull);
      expect(SocialAuthService.combineAppleName(null, null), isNull);
    });

    test('TC-SOCIAL-003: OAuth config resolves web redirect with trailing slash and flags missing native IDs', () {
      expect(
        OAuthConfig.resolveWebRedirectUrl(configured: '', origin: 'http://localhost:8080'),
        equals('http://localhost:8080/'),
      );
      expect(
        OAuthConfig.resolveWebRedirectUrl(
          configured: ' https://resalehub.in ',
          origin: 'http://localhost:8080',
        ),
        equals('https://resalehub.in/'),
      );
      // Deep-linked ad page returns guest right back to that listing after OAuth
      expect(
        OAuthConfig.resolveWebRedirectUrl(
          configured: '',
          currentUri: Uri.parse('https://resalehub.in/ad?id=ad-99&code=stale'),
        ),
        equals('https://resalehub.in/ad?id=ad-99'),
      );
      // Hash-routed deep link preserves /#/ad?id=... with leading slash after port
      expect(
        OAuthConfig.resolveWebRedirectUrl(
          configured: '',
          currentUri: Uri.parse('http://localhost:8080/#/ad?id=ad-77'),
        ),
        equals('http://localhost:8080/#/ad?id=ad-77'),
      );
      // Direct /login route resets cleanly to root origin with trailing slash
      expect(
        OAuthConfig.resolveWebRedirectUrl(
          configured: '',
          currentUri: Uri.parse('https://resalehub.in/login'),
        ),
        equals('https://resalehub.in/'),
      );

      // Android needs only the web client ID
      expect(OAuthConfig.hasNativeGoogleConfigFor(TargetPlatform.android, webClientId: '', iosClientId: ''), isFalse);
      expect(OAuthConfig.hasNativeGoogleConfigFor(TargetPlatform.android, webClientId: 'w', iosClientId: ''), isTrue);
      // iOS needs both
      expect(OAuthConfig.hasNativeGoogleConfigFor(TargetPlatform.iOS, webClientId: 'w', iosClientId: ''), isFalse);
      expect(OAuthConfig.hasNativeGoogleConfigFor(TargetPlatform.iOS, webClientId: 'w', iosClientId: 'i'), isTrue);
    });
  });

  group('TC-PUSH: PushNotificationService Payload Parsing & Web/Test No-Op Safety', () {
    test('TC-PUSH-001: parseChatTapPayload extracts full fields, recovers from thread_id, and rejects malformed payloads', () {
      // 1. Standard FCM data payload from send-chat-push
      final full = PushNotificationService.parseChatTapPayload({
        'type': 'chat_message',
        'thread_id': 'ad-111_buyer-222',
        'listing_id': 'ad-111',
        'buyer_id': 'buyer-222',
        'sender_name': 'Ramesh Kumar',
      });
      expect(full, isNotNull);
      expect(full!.listingId, equals('ad-111'));
      expect(full.buyerId, equals('buyer-222'));
      expect(full.threadId, equals('ad-111_buyer-222'));
      expect(full.senderName, equals('Ramesh Kumar'));
      expect(full.routeName, contains('/chat?'));
      expect(full.routeName, contains('id=ad-111'));
      expect(full.routeName, contains('buyerId=buyer-222'));

      // 2. Fallback extraction when only thread_id is present
      final recovered = PushNotificationService.parseChatTapPayload({
        'thread_id': 'ad-555_buyer-777',
      });
      expect(recovered, isNotNull);
      expect(recovered!.listingId, equals('ad-555'));
      expect(recovered.buyerId, equals('buyer-777'));
      expect(recovered.threadId, equals('ad-555_buyer-777'));

      // 3. Malformed / empty / non-chat payloads return null safely
      expect(PushNotificationService.parseChatTapPayload(null), isNull);
      expect(PushNotificationService.parseChatTapPayload(const {}), isNull);
      expect(
        PushNotificationService.parseChatTapPayload({
          'type': 'promo_blast',
          'listing_id': 'ad-111',
        }),
        isNull,
      );
      expect(
        PushNotificationService.parseChatTapPayload({
          'type': 'chat_message',
          'listing_id': '   ',
        }),
        isNull,
      );
    });

    test('TC-PUSH-002: Service lifecycle calls are safe no-ops when Firebase is uninitialized', () async {
      await PushNotificationService.initialize();
      await PushNotificationService.registerDeviceForAuthenticatedUser('user-1');
      await PushNotificationService.syncNotificationsEnabled(false);
      await PushNotificationService.unregisterDeviceBeforeSignOut();
      PushNotificationService.flushPendingTapNavigation();
    });
  });
}