# ResaleHub — Master Functional Specification

**Document Path:** `docs/MASTER_FUNCTIONAL_SPEC.md`  
**Repository:** `resale_marketplace` (`https://github.com/bharathkommuri-creator/Bharath_marketplace.git`, branch `main`)  
**Production Domain:** `https://resalehub.in` (Netlify project `resalehub-app`)  
**Specification Basis:** 100% derived from implemented source files in `lib/`, `pubspec.yaml`, `supabase/`, `web/`, `android/`, `ios/`, and `.github/workflows/`.

---

## 1. Project Overview & Tech Stack

### 1.1 Product Summary
**ResaleHub** is a cross-platform marketplace (Web, Android, and iOS) that lets original booking holders (**Sellers**) resell non-refundable service reservations they can no longer use—spanning **Hotels**, **Venues**, **Photography**, **Catering**, **Gyms**, **Events**, and **Others**—at a discount to **New Buyers**. Buyers can browse listings as guests, log in to inspect host/property verification contacts and Google Maps links, chat privately 1-to-1 with sellers inside the app, and coordinate reservation name reassignment directly with the **Service Provider / Host**.

### 1.2 Toolchain & Runtime Versions
| Component | Version / Configuration | Source in Repo |
|---|---|---|
| **Flutter SDK** | `3.50.2` (stable channel) | Environment / `pubspec.lock` |
| **Dart SDK** | `3.14.2` (`sdk: '>=3.0.0 <4.0.0'`) | `pubspec.yaml` |
| **Material Design** | Material 3 (`useMaterial3: true`), Emerald White & Green palette, `Inter` font family | `lib/theme/app_theme.dart` |
| **Android Target** | `namespace` / `applicationId`: `in.resalehub.app`, `compileSdk = 36`, `targetSdk = 36`, Java/Kotlin JVM `17`, NDK `28.2.13676358` | `android/app/build.gradle`, `android/app/src/main/AndroidManifest.xml` |
| **iOS Target** | Bundle ID `in.resalehub.app`, Display Name `ResaleHub`, Camera & Photo Library usage descriptions configured | `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist` |
| **Web Target** | Single-Page Application (`build/web`) + standalone static legal pages (`privacy.html`, `terms.html`) + PWA `manifest.json` | `web/`, `netlify.toml`, `web/_redirects` |

### 1.3 Key Dependencies (`pubspec.yaml`)
| Package | Version Constraint | Purpose in Codebase |
|---|---|---|
| `supabase_flutter` | `^2.8.0` | Authentication, PostgreSQL REST/RPC queries, Realtime WebSockets (`transfer_chats`), and Storage uploads/deletes |
| `provider` | `^6.1.1` | `ChangeNotifier`-based state management (`NavigationProvider`, `AuthProvider`, `MarketplaceProvider`, `TransferProvider`, `ChatNotificationProvider`) |
| `sentry_flutter` | `^8.9.0` | Crash reporting and performance tracing (`tracesSampleRate: 0.2`, `profilesSampleRate: 0.1`) |
| `flutter_dotenv` | `^5.1.0` | Local `.env` fallback loader when compile-time `--dart-define` values are absent |
| `image` | `^4.3.0` | Pure-Dart cross-platform EXIF orientation baking, max-1280px proportional resize, bottom-right `"ResaleHub"` plain-text watermarking, and JPEG compression |
| `image_picker` | `^1.1.2` | Multi-photo gallery picker (`pickMultiImage`) and single camera/gallery capture (`pickImage`) |
| `shared_preferences` | `^2.3.2` | Persists saved city/All-India preference, per-thread `chat_last_seen_*` timestamps, and `notifications_enabled` toggle |
| `http` | `^1.2.1` | HTTPS IP geolocation requests (`ipwho.is` primary, `ipapi.co` fallback) |
| `url_launcher` | `^6.3.1` | Launches `tel:`, WhatsApp (`wa.me` / `api.whatsapp.com`), Telegram, Facebook, X/Twitter, `mailto:`, Google Maps, and legal HTML pages |
| `intl` | `^0.19.0` | Indian Rupee currency (`₹`, locale `'en_IN'`, 0 decimal digits) and date formatting |
| `uuid` | `^4.4.0` | V4 UUID generation for new listing IDs and Storage object filenames |
| `google_fonts`, `flutter_animate`, `flutter_svg`, `cupertino_icons` | `^6.1.0`, `^4.5.0`, `^2.3.0`, `^1.0.6` | UI typography/icons/animations support |
| `app_links` *(override)* | `6.3.3` | Dependency override for link handling compatibility |

### 1.4 External Services
1. **Supabase Auth:** Email/password registration & login, signup confirmation resend, password recovery email + session update, and user deletion via `SECURITY DEFINER` RPC.
2. **Supabase PostgreSQL & Realtime:** Hosts `profiles`, `resale_listings`, `transfer_chats` (Realtime-enabled), `listing_reports`, `public_resale_listings` view, and `delete_own_account()` RPC.
3. **Supabase Storage:** Public buckets `listing-images` and `avatar-images` scoped under `{userId}/...` folders.
4. **Sentry:** Error & performance telemetry when `SENTRY_DSN` is supplied.
5. **IP Geolocation APIs:** `https://ipwho.is/` (4s timeout) and `https://ipapi.co/json/` (3s fallback timeout).
6. **Netlify & Namecheap DNS:** Hosts `build/web` at `https://resalehub.in` (`resalehub-app.netlify.app`).
7. **GitHub Actions:** `.github/workflows/db-backup.yml` runs nightly `pg_dump` backups (PostgreSQL 17 client) at `02:00 UTC` with 30-day artifact retention.

---

## 2. User Roles & Access Matrix

### 2.1 How Roles Exist in Code & Database
- **Enum in Dart (`lib/models/profile.dart`) & Postgres (`public.user_role`):** `buyer` (`New Buyer`), `seller` (`Original Buyer (Seller)`), `service_provider` (`Service Provider`).
- **Actual Registration & Runtime Behavior:**
  - All self-service sign-ups (`AuthProvider.signUp` and Postgres trigger `public.handle_new_user()`) strictly assign `role = 'buyer'`. `AuthProvider.signUp` explicitly rejects any non-`buyer` role argument.
  - **Any authenticated user** (even with `role == buyer`) can **both** post/edit/delete their own resale listings (acting as Seller on listings where `seller_id == auth.uid()`) **and** inquire/chat on other users' listings (acting as Buyer).
  - **`Verified` Status:** There is **no separate "Verified User" login tier** enforced in permissions. Instead:
    1. Listings carry a boolean `resale_listings.is_verified` column (forced to `false` on client creation; renders `"Verified"` / `"Provider Verified"` badges when `true` in DB).
    2. `PublicProfileScreen` displays accurate non-custodial badges (`Direct P2P Member`, `Verify with Host Directly`) and maps `profile.role` to a colored role label (`Marketplace Member`, `Verified Seller`, or `Service Provider`).
  - **`Admin` Role:** There is **no in-app Admin UI or `admin` enum value** in `lib/`. Administrative actions (such as setting `resale_listings.is_verified = true` or changing a user's `profiles.role` to `'seller'` or `'service_provider'`) can only be performed directly in Supabase Dashboard / SQL using `postgres` / `service_role`.

### 2.2 Complete Permissions Matrix

| Capability / Resource | Guest (Unauthenticated) | Authenticated User (Non-Owner / Buyer) | Authenticated User (Listing / Account Owner) | Verified Listing / Role Flag (`is_verified` / `service_provider`) | Admin (Supabase Dashboard / `service_role` Only) |
|---|---|---|---|---|---|
| Browse home feed, search, filter categories & cities | Allowed (reads `public_resale_listings` view only) | Allowed (reads `resale_listings` + `profiles` join) | Allowed | Same as Authenticated | Full DB access |
| View ad photo carousel, OLX photo popup, price, discount, event date, description, reason | Allowed | Allowed | Allowed | Displays `"Verified"` / `"Provider Verified"` badge on card & detail page | Full DB access |
| View Seller name & open `Member Profile` (`PublicProfileScreen`) | **Hidden in UI & NULL in DB view** (`seller_id = NULL`) | Allowed | Allowed | Role badge renders blue (`Service Provider`) or green (`Verified Seller`) | Full DB access |
| View Host/Provider name, phone number, WhatsApp/Call actions, & Google Maps link | **Hidden in UI & masked (`''`) in DB view** | Allowed (phone masked `+91 •••••` until tapping `Show Number`) | Allowed | Same as Authenticated | Full DB access |
| Share ad link / social share modal (`ShareAdModal`) | Allowed | Allowed | Allowed | Same | N/A |
| Report a suspicious listing (`Report Listing` → `public.listing_reports`) | Prompted to log in (`requireLogin`) | **Allowed** (1 report per `(listing_id, reporter_id)`; `auth.uid() = reporter_id`) | **Hidden / Blocked on own listing** (`!isOwner`) | Same | Full DB moderation access |
| Create a new listing (`+ Post Free Ad` / `/create-ad`) | Prompted to log in (`requireLogin` / `AuthGuard`) | Allowed (becomes Owner of that listing; `is_verified` set to `false`) | Allowed | Cannot self-set `is_verified = true` | Can edit any row in DB |
| Edit or Delete an existing listing + delete listing photos | Blocked (UI hidden + RLS `REVOKE` on `anon`) | **Blocked** (UI hides Edit/Delete + RLS `auth.uid() = seller_id`) | **Allowed** (own listings & `{userId}/...` Storage files only) | Same as Owner | Can edit/delete any row/file |
| Start 1-to-1 private chat on a listing | Prompted to log in (`AuthGuard` on `/chat`) | **Allowed** (creates thread `{listingId}_{buyerId}`) | **Blocked on own listing** (`"This is your own listing."` SnackBar); can reply to buyers via `My Chats` | Same | Full DB access |
| Read / delete messages in a chat thread | Blocked (`REVOKE ALL` on `transfer_chats` from `anon`) | **Only in own threads** (`sender_id = auth.uid()` or `buyer_id = auth.uid()`) | **Only on threads for own listings** (`rl.seller_id = auth.uid()`) | Same | Full DB access |
| View `Account` tab, upload avatar, toggle in-app notifications | Hidden (`Log In` shown instead of `Account` tab) | Allowed (own profile only; `auth.uid() = id`) | Allowed (own profile only) | Role badge reflects DB `role` | Full DB access |
| Permanently delete account (`Delete Account` → `delete_own_account()`) | Not available | Allowed (deletes **own** account, profile, ads, chats, & Storage files) | Allowed (deletes **own** account & all owned ads/photos/chats) | Same | Can delete any user in Supabase Auth |
| View static Legal pages (`/privacy.html`, `/terms.html`) & Support modal | Allowed | Allowed | Allowed | Allowed | Allowed |

---

## 3. Complete Screen & Navigation Map

### 3.1 Routing Architecture
- **Root Widget:** `ResaleMarketplaceApp` (`lib/main.dart`) owns a `Navigator` (keyed by `InAppNotificationService.navigatorKey` with `reportsRouteUpdateToEngine: false`) observed by `NavigationProvider.navigatorObserver`.
- **Browser & System Back Integration:** `ResaleMarketplaceApp` implements `WidgetsBindingObserver` (`didPopRoute` for Android hardware/gesture Back; `didPushRouteInformation` for Web multi-entry `window.history` Back/Forward).
- **Deep-Link Stack Seeding:** When launched directly on `/ad`, `/chat`, `/create-ad`, or `/login`, `_generateInitialRoutes` seeds `AuthGate` (`/`) underneath the target route so in-app Back navigation returns to the full navigation shell.

### 3.2 Complete Screen, Route, & Modal Inventory

| Route / URL Pattern | Screen / Widget Class | Source File Path | Auth Requirement | Entry Points |
|---|---|---|---|---|
| `/` | `AuthGate` → `MainNavigationShell` (Tab 0: `MarketplaceFeedScreen`) | `lib/main.dart`, `lib/views/navigation/main_navigation_shell.dart`, `lib/views/feed/marketplace_feed_screen.dart` | Public (Guest & Logged-in) | Default app launch, brand logo tap, `Explore Deals` / `Explore` tab, Back from sub-tabs/categories |
| `/?category=<Name>` | `MainNavigationShell` (Tab 0 filtered by category) | `lib/providers/navigation_provider.dart`, `lib/views/feed/widgets/category_selector.dart` | Public | Category chips (`Hotels`, `Venues`, etc.) or footer category links |
| `/chats` | `MainNavigationShell` (Tab 1: `ChatsListScreen` or `GuestLoginPrompt`) | `lib/views/chats/chats_list_screen.dart`, `lib/views/auth/auth_guard.dart` | Public shell; `ChatsListScreen` requires login | Desktop `My Chats` nav button or Mobile `Chats` bottom dock item |
| `/my-ads` | `MainNavigationShell` (Tab 2: `MyAdsScreen` or `GuestLoginPrompt`) | `lib/views/my_ads/my_ads_screen.dart`, `lib/views/auth/auth_guard.dart` | Public shell; `MyAdsScreen` requires login | Desktop `My Ads` nav button or Mobile `My Ads` bottom dock item |
| `/account` | `MainNavigationShell` (Tab 3: `ProfileAccountScreen` or `GuestLoginPrompt`) | `lib/views/profile/profile_account_screen.dart`, `lib/views/auth/auth_guard.dart` | Tab visible only when `isLoggedIn == true` (direct `/account` URL shows `GuestLoginPrompt` if logged out) | Desktop `Account` nav button or Mobile `Account` bottom dock item |
| `/login` | `AuthScreen(popOnLogin: true)` | `lib/views/auth/auth_screen.dart`, `lib/views/auth/auth_guard.dart` | Public | Top-right / bottom-bar `Log In`, `requireLogin(context)` on guest actions, `/login` deep link |
| *(Password Recovery State)* | `_PasswordRecoveryScreen` (rendered by `AuthGate`) | `lib/main.dart` | Active Supabase recovery session (`AuthChangeEvent.passwordRecovery`) | Clicking a password reset email link sent by Supabase Auth |
| `/ad?id=<listingId>` | `BookingDetailScreen` (push) or `AdPageResolver` → `BookingDetailScreen` (deep link) | `lib/views/detail/booking_detail_screen.dart`, `lib/views/navigation/page_route_resolvers.dart` | Public (masks seller/host/contact for guests) | Tapping any `ListingCard`, `MyAdsScreen` → `View` / `View Ad Details`, `PublicProfileScreen` card, or shared URL |
| `/create-ad` | `CreateListingScreen` (wrapped in `AuthGuard` on deep link) | `lib/views/seller/create_listing_screen.dart` | Authenticated (`requireLogin` / `AuthGuard`) | `+ Post Free Ad` (desktop), `Post Ad` capsule (mobile), `MyAdsScreen` → `+ Post New Ad` / `Publish Your First Ad`, or `/create-ad` URL |
| `/edit-ad?id=<listingId>` | `EditListingScreen` | `lib/views/seller/edit_listing_screen.dart` | Authenticated Listing Owner | `MyAdsScreen` → `Edit Ad` / `Edit Listing`, or `BookingDetailScreen` → `Edit Ad` |
| `/chat?id=<listingId>` | `ChatDetailScreen` (push) or `AuthGuard(child: ChatPageResolver)` (deep link / banner tap) | `lib/views/chats/chat_detail_screen.dart`, `lib/views/navigation/page_route_resolvers.dart` | Authenticated | `BookingDetailScreen` → `Chat with Seller`, `ChatsListScreen` thread tap, In-app notification banner tap, or `/chat?id=...` URL |
| `/seller?id=<sellerId>` | `PublicProfileScreen` | `lib/views/profile/public_profile_screen.dart` | Authenticated (entry link hidden for guests) | Tapping the seller info bar on `BookingDetailScreen` |
| *(Modal / Dialog)* | `_OlxPhotoLightboxDialog` | `lib/views/detail/booking_detail_screen.dart` | Public | Tapping any photo or `1/N` / `View Photo` badge on `BookingDetailScreen` |
| *(Modal / Dialog)* | `LocationPickerModal` | `lib/views/feed/widgets/location_picker_modal.dart` | Public | Tapping the `All India` / `<City, State>` location pill next to the search bar |
| *(Modal / Dialog)* | `ShareAdModal` | `lib/views/common/share_ad_modal.dart` | Public | Share icon on `ListingCard`, `BookingDetailScreen` app bar, `"Share This Deal with Friends"` button, or `MyAdsScreen` |
| *(Modal / Dialog)* | `Host & Service Provider Details` dialog | `lib/views/detail/booking_detail_screen.dart` | Authenticated | Tapping `Contact Service Provider / Host` on `BookingDetailScreen` |
| *(Modal / Dialog)* | `ReportAdDialog` (`Report Listing`) | `lib/views/detail/widgets/report_ad_dialog.dart` | Authenticated Non-Owner (`requireLogin` for guests) | `Report Listing` icon/button on `BookingDetailScreen` (`!isOwner`) |
| *(Modal / Dialog)* | Account Info Dialogs (`Direct Handover & Safety Guide`, `Service Provider Verification`, `Help & Support`) | `lib/views/profile/profile_account_screen.dart` | Authenticated | Tapping any of the 3 info tiles on `ProfileAccountScreen` |
| *(Modal / Dialog)* | `DeleteAdDialog` | `lib/views/my_ads/widgets/delete_ad_dialog.dart` | Authenticated Listing Owner | `MyAdsScreen` → `Delete Ad` or `BookingDetailScreen` → `Delete Listing` |
| *(Modal / Dialog)* | `Delete Account` confirmation dialog | `lib/views/profile/profile_account_screen.dart` | Authenticated | `ProfileAccountScreen` → `Delete Account` |
| *(Overlay Banner)* | `_InAppNotificationWidget` | `lib/services/in_app_notification_service.dart` | Authenticated | Triggered automatically by `ChatNotificationProvider` when a new message arrives in a closed thread |
| `/privacy.html`, `/terms.html` | Static HTML legal pages | `web/privacy.html`, `web/terms.html` | Public | `MarketplaceFooter` links (`Privacy Policy`, `Terms of Use`, `Delete Account Info`) or direct URL |
| *(Configuration Error)* | Startup configuration error `Scaffold` | `lib/main.dart` | Public | Shown only if `SUPABASE_URL` or `SUPABASE_ANON_KEY` is missing at startup |

---

## 4. Feature-by-Feature Complete Breakdown

### Feature Index (All 27 Implemented Features)
- **F-01:** Environment Bootstrap, Crash Tracking (Sentry), & Missing-Config Fail-Safe
- **F-02:** Guest Browsing Mode & Dual-Layer Contact Masking
- **F-03:** On-Demand Login Gate (`requireLogin`) & Deep-Link `AuthGuard`
- **F-04:** User Sign-Up (Email & Mobile Number Registration) & Server-Side Buyer Role Assignment
- **F-05:** Email/Password Login, Password `Show`/`Hide` Toggle, & Friendly Error Mapping
- **F-06:** Session Persistence & Missing-Profile Auto-Heal
- **F-07:** Resend Signup Confirmation Email
- **F-08:** Forgot Password Email Request & In-App Password Recovery Screen
- **F-09:** User Logout & Multi-Provider Session Reset
- **F-10:** Responsive Navigation Shell (Desktop Top Navbar & Mobile Capsule Dock)
- **F-11:** Multi-Entry Web Browser History & System Back-Button Coordination
- **F-12:** Marketplace Home Feed, Hero Banner, How-It-Works Strip, & Infinite Scroll Pagination
- **F-13:** Real-Time Keyword Search Filter
- **F-14:** Category Filtering (Horizontal Chips & Footer Category Shortcuts)
- **F-15:** Location Filtering, Popular Cities Modal, IP Geolocation Auto-Detect, & Preference Persistence
- **F-16:** Ad Detail Page & Direct Deep-Link Resolution (`/ad?id=...`)
- **F-17:** OLX-Style Full-Screen Photo Lightbox Popup (Zoom, Keyboard Shortcuts, & Thumbnail Strip)
- **F-18:** Host / Service Provider Verification Contact Modal (Masked Phone Reveal, Call, WhatsApp, & Google Maps)
- **F-19:** Social Ad Sharing & Clipboard Link Modal (`ShareAdModal`)
- **F-20:** Create Resale Listing (`Post Free Ad`) & Form Validation Suite
- **F-21:** Multi-Photo Picker (Up to 5), Cover Selector, Client-Side Compression, & Bottom-Right Watermark
- **F-22:** Seller Ads Dashboard (`My Listed Ads`), Edit Listing, & Orphaned Storage Cleanup
- **F-23:** Delete Listing with OLX-Style Exit-Reason Survey Dialog
- **F-24:** Private 1-to-1 Buyer-Seller Chat, Optimistic Messaging, & Message/Thread Deletion
- **F-25:** Unread Message Badges, Realtime + 15s Polling Fallback, Heads-Up Banner Alerts, & Notification Toggle
- **F-26:** Account Profile, Avatar Upload, Public Member Profile, Permanent Account Deletion, & Legal/Support Pages
- **F-27:** App-Store-Compliant In-App Report Listing Flow (`ReportAdDialog` & `public.listing_reports`)

---

### F-01: Environment Bootstrap, Crash Tracking (Sentry), & Missing-Config Fail-Safe
- **What it does:** Loads Supabase and Sentry configuration at app launch, initializes `Supabase` and `SentryFlutter`, and displays a safe diagnostic screen instead of crashing if required credentials are missing.
- **Exact user flow:**
  1. User opens the web app or mobile app.
  2. On Web, `web/index.html` displays the top-left `ResaleHub` loading header (`#loading-header`) while the Flutter engine initializes, then hides `#loading-header` before `appRunner.runApp()`.
  3. `main()` reads compile-time defines (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SENTRY_DSN`) and falls back to loading `.env` asset if defines are empty.
  4. If `SUPABASE_URL` or `SUPABASE_ANON_KEY` is still empty, the app renders a centered message: `"Configuration error: SUPABASE_URL / SUPABASE_ANON_KEY missing."`
  5. Otherwise, Supabase and Sentry initialize and `ResaleMarketplaceApp` launches into `AuthGate`.
- **Business rules, validations, and edge cases:**
  - Compile-time `--dart-define-from-file=.env` takes priority over `dotenv.load(fileName: '.env')` because static hosts like Netlify Drop ignore dotfiles during folder upload.
  - `SentryFlutter.init` sets `environment` to `'development'` when `SENTRY_DSN` is empty (disabling network transmission) and `'production'` when populated, with `tracesSampleRate = 0.2` and `profilesSampleRate = 0.1`.
- **Frontend implementation:** `lib/main.dart` (`main()`, `ResaleMarketplaceApp`), `web/index.html`.
- **Backend implementation:** `Supabase.initialize(url: ..., publishableKey: ...)`.

---

### F-02: Guest Browsing Mode & Dual-Layer Contact Masking
- **What it does:** Lets unauthenticated visitors land directly on the marketplace feed, browse deals, search/filter, view photos, and read descriptions while hiding seller identity, host name, host phone number, Google Maps links, and chat both in the UI and at the database level.
- **Exact user flow:**
  1. Unauthenticated visitor opens `https://resalehub.in` (or mobile app).
  2. Feed loads immediately without forcing a login wall.
  3. On every `ListingCard`, the host line displays `"Log in to see host details"` instead of `providerName`.
  4. Visitor clicks a card to open `BookingDetailScreen`:
     - Photo carousel, lightbox popup, prices, discount, `Event Date`, `Description & Booking Inclusions`, and `Reason for Reselling` are visible.
     - `Host / Provider` tile displays `"Log in to view"`.
     - Seller profile strip, `Chat with Seller`, and `Contact Service Provider / Host` are replaced by a lock card titled `"Log in to contact the seller & host"` with a `"Log In / Sign Up"` button.
  5. Clicking `My Chats` / `Chats` or `My Ads` displays `GuestLoginPrompt` (`"Log in to see your chats"` / `"Log in to manage your ads"`).
  6. The `Account` tab is hidden completely; guests see a green `Log In` button instead.
- **Business rules, validations, and edge cases:**
  - Server-side protection: When `Supabase.instance.client.auth.currentUser == null`, `MarketplaceProvider` queries `public.public_resale_listings` (falling back to `resale_listings` only if the view hasn't been created). The SQL view returns `''` for `provider_name`, `provider_phone`, and `map_url`, and `NULL` for `seller_id` whenever `auth.uid() IS NULL`.
  - Direct anonymous REST queries to `public.resale_listings`, `public.profiles`, and `public.transfer_chats` are blocked via `REVOKE ALL ... FROM anon`.
- **Frontend implementation:** `lib/main.dart` (`AuthGate`), `lib/views/navigation/main_navigation_shell.dart`, `lib/views/feed/widgets/listing_card.dart`, `lib/views/detail/booking_detail_screen.dart`, `lib/views/auth/auth_guard.dart` (`GuestLoginPrompt`), `lib/providers/marketplace_provider.dart` (`_isGuestSession`, `_fetchListingRows`, `getOrFetchListing`).
- **Backend implementation:** View `public.public_resale_listings` (`WITH (security_invoker = false)`), `REVOKE ALL` on `resale_listings`, `profiles`, `transfer_chats` from `anon` (`supabase/migrations/20261210_production_rls_and_delete_account.sql`).

---

### F-03: On-Demand Login Gate (`requireLogin`) & Deep-Link `AuthGuard`
- **What it does:** Intercepts account-only actions or protected deep links for guests, presents `AuthScreen`, and seamlessly resumes and unmasks data once login succeeds.
- **Exact user flow:**
  1. Guest clicks `Log In`, `+ Post Free Ad` / `Post Ad`, or `Log In / Sign Up` inside `GuestLoginPrompt` / `BookingDetailScreen`.
  2. `requireLogin(context)` clears any stale auth error and pushes `AuthScreen(popOnLogin: true)` at route `/login`.
  3. Upon successful login or sign-up, `AuthScreen` auto-pops itself, `requireLogin` awaits `marketplace.loadListings()` to replace guest-masked rows with unmasked rows, and returns `true` so the caller continues (e.g., opening `CreateListingScreen` or unmasking `BookingDetailScreen`).
  4. If a guest navigates directly to `/chat?id=...` or `/create-ad`, `AuthGuard` renders `AuthScreen` inline and automatically swaps to the protected child widget as soon as `AuthProvider.isLoggedIn` becomes `true`.
- **Business rules, validations, and edge cases:**
  - `AdPageResolver` listens for guest-to-authenticated transitions in `didChangeDependencies()` and re-runs `getOrFetchListing(listingId)` (which bypasses any cached guest row whose `sellerId` is empty) so deep-linked ads outside page 1 also unmask immediately after login.
- **Frontend implementation:** `lib/views/auth/auth_guard.dart` (`requireLogin`, `AuthGuard`), `lib/views/navigation/page_route_resolvers.dart` (`AdPageResolver`), `lib/providers/marketplace_provider.dart` (`getOrFetchListing`).
- **Backend implementation:** Transitions Supabase client from `anon` JWT to authenticated user session JWT, unlocking `public.resale_listings` + `public.profiles` join.

---

### F-04: User Sign-Up (Email & Mobile Number Registration) & Server-Side Buyer Role Assignment
- **What it does:** Registers a new ResaleHub user account with full name, validated mobile number, email, and password, persisting the user's phone number into `public.profiles.phone`.
- **Exact user flow:**
  1. User opens `ResaleHub Login Portal` (`AuthScreen`) and selects the `Sign Up` pill tab (or taps `"Sign Up here"`).
  2. User enters `Full Name:` (hint `Name`), `Mobile Number:` (hint `Enter number`), `Email Address:` (hint `name@example.com`), and `Create Password:` (hint `Minimum 6 characters`, with `Show`/`Hide` toggle).
  3. User taps `"Create Free Account →"`.
  4. Client validates inputs (including 7–15 digit mobile validation), then calls `AuthProvider.signUp(..., phone: phone)`.
  5. If email confirmation is disabled in Supabase, a session is returned immediately, the user's `profiles` row (including `phone`) is fetched (or auto-healed/backfilled), and the user lands in the app logged in. If email confirmation is enabled (`response.session == null`), the screen displays `"Check your email and confirm your account before signing in."` along with a `"Resend Confirmation Email"` button.
- **Business rules, validations, and edge cases:**
  - Client validations before network call:
    - Empty `Full Name` → SnackBar `"Please enter your full name."`
    - Empty `Mobile Number` → SnackBar `"Please enter your mobile number."`
    - Invalid `Mobile Number` (fewer than 7 or more than 15 digits after stripping spaces, `+`, `-`, parentheses via `AuthProvider.validateMobileNumber`) → SnackBar `"Please enter a valid mobile number (7–15 digits)."`
    - Empty email or missing `@` or `.` → SnackBar `"Please enter a valid email address."`
    - Password `< 6` chars → SnackBar `"Password must be at least 6 characters."`
  - Role hardening: `AuthProvider.signUp` rejects any `role != UserRole.buyer` (`"New accounts must be registered as buyers."`) and always passes `'role': 'buyer'` and `'phone': cleanPhone` in user metadata; `handle_new_user()` trigger hardcodes `'buyer'` and writes `raw_user_meta_data->>'phone'` into `public.profiles.phone`.
- **Frontend implementation:** `lib/views/auth/auth_screen.dart` (`_buildSignupFormView`), `lib/providers/auth_provider.dart` (`signUp`, `validateMobileNumber`), `lib/models/profile.dart` (`Profile.phone`).
- **Backend implementation:** `Supabase.instance.client.auth.signUp` (with `emailRedirectTo: kIsWeb ? Uri.base.origin : null` and `data: {'full_name', 'role', 'phone'}`), Postgres trigger `on_auth_user_created` → `public.handle_new_user()` inserting `phone` into `public.profiles` (`supabase/migrations/20261213_profile_phone_and_listing_reports.sql`).

---

### F-05: Email/Password Login, Password `Show`/`Hide` Toggle, & Friendly Error Mapping
- **What it does:** Signs existing users in via email and password, lets users unmask password dots to verify typing, and translates raw Supabase/network errors into plain-English guidance.
- **Exact user flow:**
  1. On the `Log In` tab of `AuthScreen`, user enters `Email Address:` (hint `name@example.com`) and `Password` (hint `Password`).
  2. Optional: User taps `Show` inside the password box to unmask characters (button switches to `Hide`) and taps `Hide` to re-mask.
  3. User taps `"Log In to Account →"`.
  4. Spinner replaces button label while `AuthProvider.login` authenticates and loads the user's `profiles` record (including `phone`).
  5. On success, `AuthGate` / `requireLogin` refreshes listings and initializes `ChatNotificationProvider`.
- **Business rules, validations, and edge cases:**
  - Email is trimmed and lowercased (`email.trim().toLowerCase()`).
  - Empty email or password → SnackBar `"Please enter both email and password."`
  - `AuthProvider.formatAuthError` mappings:
    - Network / `Failed to fetch` / `ClientException` / `SocketException` → `"Unable to reach the authentication server. Please check your internet connection or disable ad-blockers for localhost."`
    - `invalid login credentials` / `invalid_credentials` → `'Invalid email or password. If you don\'t have an account yet, please tap the "Sign Up" tab above.'`
    - `user already registered` / `already exists` → `'An account with this email already exists. Please switch to "Log In" above.'`
    - `email not confirmed` → `'Please check your email inbox and confirm your account before logging in.'`
    - `over_email_send_rate_limit` / `email rate limit exceeded` / `rate limit` → `'Too many emails were sent recently. Please wait a few minutes before requesting another email.'`
    - `password should be at least 6` → `'Password must be at least 6 characters long.'`
- **Frontend implementation:** `lib/views/auth/auth_screen.dart` (`_buildLoginFormView`, `_buildShowPasswordButton`), `lib/providers/auth_provider.dart` (`login`, `formatAuthError`).
- **Backend implementation:** `Supabase.instance.client.auth.signInWithPassword`, `SELECT id, full_name, email, role, phone, avatar_url, created_at FROM public.profiles WHERE id = userId`.

---

### F-06: Session Persistence & Missing-Profile Auto-Heal
- **What it does:** Automatically restores an existing logged-in Supabase session across browser refreshes or mobile app restarts, and repairs missing `public.profiles` rows if an `auth.users` account lacks one.
- **Exact user flow:**
  1. Logged-in user refreshes the browser (`F5`) or closes and relaunches the Android/iOS app.
  2. `AuthProvider()` constructor calls `_initSupabaseSession()`, reads `Supabase.instance.client.auth.currentSession`, and fetches `public.profiles`.
  3. If `profiles` returns `null` for an authenticated `currentUser`, `_fetchProfileFromSupabase` auto-upserts a buyer profile row derived from `userMetadata['full_name']` or the email prefix, keeping the user signed in seamlessly.
- **Business rules, validations, and edge cases:**
  - All `Supabase.instance.client` calls in `AuthProvider` initialization are wrapped in `try/catch` so unit/widget tests can instantiate `AuthProvider()` without initializing Supabase.
- **Frontend implementation:** `lib/providers/auth_provider.dart` (`_initSupabaseSession`, `_fetchProfileFromSupabase`).
- **Backend implementation:** `public.profiles` `SELECT` and `UPSERT` (`Users insert own profile` / `Users update own profile` RLS policies).

---

### F-07: Resend Signup Confirmation Email
- **What it does:** Allows users whose account is awaiting email verification to request a fresh confirmation link directly from the auth error box.
- **Exact user flow:**
  1. An error message containing `"confirm"` is displayed in `_buildAuthErrorBox` on `AuthScreen` (after sign-up or login attempt when email confirmation is active).
  2. A `"Resend Confirmation Email"` button appears inside the red alert box.
  3. User taps `"Resend Confirmation Email"`.
  4. `AuthProvider.resendConfirmationEmail(email)` calls `Supabase.auth.resend(type: OtpType.signup, ...)` and shows a green SnackBar: `"Confirmation email resent to <email>. Please check your inbox."`
- **Business rules, validations, and edge cases:**
  - Validates that the email field is non-empty and contains `@` before calling Supabase (`"Enter your email address first."`).
  - Rate-limit errors map cleanly via `formatAuthError`.
- **Frontend implementation:** `lib/views/auth/auth_screen.dart` (`_buildAuthErrorBox`), `lib/providers/auth_provider.dart` (`resendConfirmationEmail`).
- **Backend implementation:** `Supabase.instance.client.auth.resend(type: OtpType.signup, email: ..., emailRedirectTo: kIsWeb ? Uri.base.origin : null)`.

---

### F-08: Forgot Password Email Request & In-App Password Recovery Screen
- **What it does:** Sends a password reset email link and, when the user opens that recovery link, automatically presents an in-app `"Set New Password"` screen to save the new password.
- **Exact user flow:**
  1. On `AuthScreen` (`Log In` tab), user taps `"Forgot Password?"`.
  2. `"Reset Password"` dialog opens, pre-populated with any text already typed in the login email box.
  3. User enters email and taps `"Send Reset Link"`.
  4. `AuthProvider.sendPasswordReset` sends the recovery email; green SnackBar confirms `"✓ Password reset link sent to <email>. Please check your inbox."`
  5. User clicks the recovery link in their email, opening ResaleHub.
  6. `AuthProvider._listenToAuthEvents()` detects `AuthChangeEvent.passwordRecovery`, sets `isPasswordRecovery = true`, and `AuthGate` renders `_PasswordRecoveryScreen` (`"Set New Password"` / `"Choose a New Password"`).
  7. User enters `New Password` and `Confirm Password` (with eye visibility toggle) and taps `"Save New Password"` (or `"Cancel"` in the app bar to dismiss via `clearPasswordRecovery()`).
  8. `AuthProvider.updatePassword` updates the Supabase user password, clears recovery mode, shows `"Password updated successfully!"`, and returns to `MainNavigationShell`.
- **Business rules, validations, and edge cases:**
  - Empty email in dialog → `"Please enter your email."`
  - New password `< 6` chars → `"Password must be at least 6 characters long."`
  - Mismatched confirmation → `"Passwords do not match."`
- **Frontend implementation:** `lib/views/auth/auth_screen.dart` (`_showForgotPasswordDialog`), `lib/providers/auth_provider.dart` (`_listenToAuthEvents`, `sendPasswordReset`, `updatePassword`, `clearPasswordRecovery`), `lib/main.dart` (`AuthGate`, `_PasswordRecoveryScreen`).
- **Backend implementation:** `Supabase.auth.resetPasswordForEmail(email, redirectTo: kIsWeb ? Uri.base.origin : null)`, `Supabase.auth.onAuthStateChange`, `Supabase.auth.updateUser(UserAttributes(password: newPassword))`.

---

### F-09: User Logout & Multi-Provider Session Reset
- **What it does:** Signs the user out of Supabase, clears local profile/recovery state, halts chat notification realtime/polling timers, resets navigation away from the `Account` tab, and reloads the feed in guest-safe mode.
- **Exact user flow:**
  1. User taps the red `"Logout"` pill in the desktop top navbar (or mobile feed top bar), OR opens the `Account` tab and taps `"Sign Out"`.
  2. `AuthProvider.logout()` signs out of Supabase and sets `isLoggedIn = false`, `currentProfile = null`.
  3. If the user was on Tab `3` (`Account`), `MainNavigationShell` automatically switches back to Tab `0` (`Explore Deals`).
  4. `AuthGate` detects `!auth.isLoggedIn && _wasLoggedIn`, calls `ChatNotificationProvider.reset()` (cancelling Realtime channel, 15s timer, and unread counts), and calls `MarketplaceProvider.loadListings()` so listings reload from `public_resale_listings` without seller/host PII.
- **Business rules, validations, and edge cases:**
  - Sign-out network exceptions are caught and logged without blocking local state cleanup.
- **Frontend implementation:** `lib/providers/auth_provider.dart` (`logout`), `lib/main.dart` (`AuthGate`), `lib/views/navigation/main_navigation_shell.dart`, `lib/views/feed/marketplace_feed_screen.dart`, `lib/views/profile/profile_account_screen.dart`, `lib/providers/chat_notification_provider.dart` (`reset`).
- **Backend implementation:** `Supabase.instance.client.auth.signOut()`.

---

### F-10: Responsive Navigation Shell (Desktop Top Navbar & Mobile Capsule Dock)
- **What it does:** Adapts primary navigation at the `768px` viewport breakpoint between a full desktop top bar and a floating mobile bottom capsule dock, preserving tab state via `IndexedStack`.
- **Exact user flow:**
  1. On viewports `>= 768px` (Desktop Web / Tablet landscape):
     - Renders a `74px`-tall top `AppBar` containing the clickable `ResaleHub` logo + subtitle, navigation buttons (`Explore Deals`, `My Chats` with red unread counter badge, `My Ads`, and `Account` when logged in), orange `"+ Post Free Ad"` CTA button, and either a green `"Log In"` button (guests) or a mint user-name pill with a red `"Logout"` button (logged-in users).
  2. On viewports `< 768px` (Mobile Web / Android / iOS):
     - Hides the desktop navbar and renders a floating rounded bottom dock (`height: 68`) with `Explore`, `Chats` (with red unread badge, capped at `99+`), center gradient `Post Ad` capsule, `My Ads`, and either `Account` (logged in) or `Log In` (guest).
- **Business rules, validations, and edge cases:**
  - `IndexedStack` keeps all 4 tab trees alive without losing scroll position when switching tabs.
  - Unread badge displays exact count up to `99` and `'99+'` for `> 99`.
- **Frontend implementation:** `lib/views/navigation/main_navigation_shell.dart` (`MainNavigationShell`).
- **Backend implementation:** None directly (consumes `AuthProvider`, `ChatNotificationProvider`, and `NavigationProvider`).

---

### F-11: Multi-Entry Web Browser History & System Back-Button Coordination
- **What it does:** Synchronizes pushed pages, top/bottom tabs, and home-feed category filters with real multi-entry browser history (`window.history`) on Web and hardware/gesture Back on Android so pressing Back steps through ResaleHub instead of exiting the site/app.
- **Exact user flow:**
  1. On Web launch, `NavigationProvider.initWebHistory` enables `SystemNavigator.selectMultiEntryHistory()` and tags the initial landing entry with `state: {'depth': 0}`.
  2. **Full Pages:** Opening an Ad (`/ad?id=...`), Log In (`/login`), Post Ad (`/create-ad`), Edit Ad (`/edit-ad?id=...`), Chat (`/chat?id=...`), or Seller Profile (`/seller?id=...`) synchronously pushes a new browser history entry during the user's click; pressing Browser Back pops that page.
  3. **Tabs (`OLX / Flipkart` single-slot pattern):** Switching from `Explore Deals` (`0`) to `My Chats` (`/chats`), `My Ads` (`/my-ads`), or `Account` (`/account`) pushes 1 history slot; switching among `My Chats` ↔ `My Ads` ↔ `Account` replaces that slot in place so pressing Back once returns directly to `Explore Deals`.
  4. **Categories (`OLX` single-slot pattern):** Selecting a category chip (e.g. `Hotels` → `/?category=Hotels`, then `Venues` → `/?category=Venues`) uses 1 category history slot; pressing Back resets the filter directly to `All` (`/`).
  5. **In-App Back Sync:** Clicking an in-app `←` back arrow, tapping `Explore Deals` directly, tapping `All` directly, or auto-closing `AuthScreen` on login reconciles `window.history.go(-delta)` post-frame so no stale history entries remain.
- **Business rules, validations, and edge cases:**
  - If a modal dialog or bottom sheet (`PopupRoute`) is open when Browser Back is clicked, open popups are dismissed first before popping the active page/tab/category step.
  - On Android, `SystemNavigator.setFrameworkHandlesBack` is dynamically toggled whenever `pushedPageCount > 0`, a popup is open, `currentTabIndex != 0`, or `selectedCategory != 'All'`.
- **Frontend implementation:** `lib/providers/navigation_provider.dart` (`NavigationProvider`, `_AppNavigatorObserver`), `lib/services/browser_history.dart`, `lib/services/browser_history_web.dart` (`dart:js_interop` `window.history.go`), `lib/services/browser_history_stub.dart`, `lib/main.dart` (`_ResaleMarketplaceAppState`).
- **Backend implementation:** None (client routing & browser History API).

---

### F-12: Marketplace Home Feed, Hero Banner, How-It-Works Strip, & Infinite Scroll Pagination
- **What it does:** Displays the main marketplace landing feed with a promotional hero banner, a compact 3-step `"How It Works"` instructional strip, responsive deal grid, pull-to-refresh, empty/error states, and automatic 20-item infinite-scroll pagination.
- **Exact user flow:**
  1. User lands on `MarketplaceFeedScreen`.
  2. Top section displays the Emerald gradient hero banner (`"Explore Booking Resales with Big Discounts"`, trust pills `"🏨 Call Property / Host Directly"`, `"💬 Chat & Negotiate Directly"`, `"🎉 Big Savings on Every Deal"`), followed by Location pill + Search bar, Category chips, and `HowItWorksBanner` (`1. Seller Lists`, `2. Buyer Chats`, `3. Booking Confirmed`).
  3. Section header displays `"Fresh Recommendations Across India"` (or `"Recommended in <Location>"` when filtered by city) and a live `"<N> Deals"` pill counter.
  4. Responsive grid renders `ListingCard` items (`4` columns `>= 1100px`, `3` columns `>= 768px`, `2` columns `< 768px`).
  5. Scrolling within `300px` of the bottom triggers `MarketplaceProvider.loadMore()` to fetch the next page of 20 listings (`range(start, end)`) and shows a bottom loading spinner while fetching.
  6. Pulling down triggers `RefreshIndicator` → `marketplace.loadListings()`.
  7. Below the grid, `MarketplaceFooter` renders platform trust badges, category/city quick filters, app store badges, and legal/support links.
- **Business rules, validations, and edge cases:**
  - Page size is `_pageSize = 20`; `hasMore` becomes `false` once fewer than 20 rows return.
  - Empty state varies by filter mode:
    - All India with search/category active → `"No resale bookings found matching your search."` / `"Try clearing your category filter or search keywords."`
    - Specific city with 0 matches → `"No active resale ads in <City> right now."` + `"Browse All India Deals"` button calling `marketplace.setAllLocations()`.
- **Frontend implementation:** `lib/views/feed/marketplace_feed_screen.dart`, `lib/views/feed/widgets/how_it_works_banner.dart`, `lib/views/feed/widgets/listing_card.dart`, `lib/providers/marketplace_provider.dart` (`loadListings`, `loadMore`, `_parseRows`).
- **Backend implementation:** Guests: `SELECT ... FROM public.public_resale_listings WHERE status = 'listed' ORDER BY created_at DESC RANGE(start, end)`. Logged-in users: `SELECT ..., profiles!resale_listings_seller_id_fkey(full_name) FROM public.resale_listings WHERE status = 'listed' ORDER BY created_at DESC RANGE(start, end)` (with legacy column fallback query if newer columns are absent).

---

### F-13: Real-Time Keyword Search Filter
- **What it does:** Filters loaded marketplace listings instantaneously as the user types keywords matching listing titles, locations, or host/provider names.
- **Exact user flow:**
  1. User types into the search field (`"Search hotels, venues, events, catering or keywords..."`) on `MarketplaceFeedScreen`.
  2. Each keystroke calls `marketplace.setSearchQuery(val)`.
  3. `filteredListings` updates immediately in-place, updating both the grid and the `"<N> Deals"` counter.
- **Business rules, validations, and edge cases:**
  - Case-insensitive substring matching (`toLowerCase().contains(_searchQuery)`) across `booking.title`, `booking.location`, and `booking.providerName`.
  - Note: For guests, `booking.providerName` from `public_resale_listings` is `''` (parsed fallback `'Verified Provider'` only when null, or `''` when empty string), so guest search matches title and location without leaking hidden host names.
  - Combines via logical `AND` with active Category and Location filters.
- **Frontend implementation:** `lib/views/feed/marketplace_feed_screen.dart` (`_buildLocationAndSearchBar`), `lib/providers/marketplace_provider.dart` (`setSearchQuery`, `filteredListings`).
- **Backend implementation:** Client-side filtering over fetched listing pages in `MarketplaceProvider`.

---

### F-14: Category Filtering (Horizontal Chips & Footer Category Shortcuts)
- **What it does:** Filters the marketplace feed across 8 category options (`All`, `Hotels`, `Venues`, `Photography`, `Catering`, `Gyms`, `Events`, `Others`) from either the top horizontal chip bar or the footer links, with full browser/Android Back-button restoration to `All`.
- **Exact user flow:**
  1. User taps a chip in `CategorySelector` (or clicks a category shortcut under `CATEGORIES` in `MarketplaceFooter`, such as `🏨 Hotels & Resorts` → `'Hotels'`, `🏛️ Banquet & Halls` → `'Venues'`, `🍽️ Catering Services` → `'Catering'`, etc.).
  2. `MarketplaceProvider.selectCategory(cat)` updates `selectedCategory`, highlights the active chip in Emerald Green (`#0F9D58`), filters `filteredListings`, and triggers `onUserCategoryChanged` so `NavigationProvider` pushes/replaces `/?category=<Cat>`.
  3. Pressing Browser Back (or Android Back) resets the active category to `'All'` via `syncCategoryFromHistory('All')`, or user taps the `'All'` chip directly.
- **Business rules, validations, and edge cases:**
  - `'All'` is a filter-only pseudo-category; `MarketplaceProvider.createListing` and `updateListing` explicitly reject `'All'` as a listing category (`"Choose a valid listing category."`).
  - Direct URL visits to `/?category=Hotels` seed the initial category filter on launch via `NavigationProvider.seedInitialCategory`.
- **Frontend implementation:** `lib/views/feed/widgets/category_selector.dart` (`CategorySelector`), `lib/views/feed/widgets/marketplace_footer.dart`, `lib/providers/marketplace_provider.dart` (`categories`, `selectCategory`, `syncCategoryFromHistory`), `lib/providers/navigation_provider.dart` (`onUserSelectedCategory`).
- **Backend implementation:** Client-side category filter over loaded listings; `resale_listings.category` `TEXT` column indexed by `idx_listings_category`.

---

### F-15: Location Filtering, Popular Cities Modal, IP Geolocation Auto-Detect, & Preference Persistence
- **What it does:** Lets users browse deals across `"All India"` (default) or narrow the feed to a specific Indian city/state via a searchable modal, footer city shortcuts, or 1-tap IP geolocation auto-detection, persisting the user's choice across sessions.
- **Exact user flow:**
  1. User taps the location pill (`"All India"` or current `<City, State>`) left of the search bar on `MarketplaceFeedScreen`.
  2. `LocationPickerModal.show(context)` opens (centered `Dialog` on screens `>= 600px`, rounded `ModalBottomSheet` on `< 600px`).
  3. User can choose one of three actions:
     - Tap `"Use current location"` (`"Auto-detect your location for nearest deals"`): calls `MarketplaceProvider.autoDetectUserLocation()` → `LocationService.detectUserLocation()`, shows spinner, sets detected city/state, closes modal, and shows SnackBar `"📍 Location set to <City, State>"`.
     - Tap `"All India / All Locations"`: calls `marketplace.setAllLocations()` and closes modal.
     - Type in `"Search city, state or area..."` (or scroll `POPULAR LOCATIONS` across 19 curated Indian cities) and tap a city: calls `marketplace.setUserLocation(loc)` and closes modal.
  4. User can also tap any city link under `POPULAR CITIES` in `MarketplaceFooter` (`Hyderabad`, `Bangalore`, `Mumbai`, `Delhi NCR`, `Chennai`, `Goa`, `Pune`, `Kolkata`), which selects that city and smooth-scrolls the feed back to `0`.
- **Business rules, validations, and edge cases:**
  - Default first-visit behavior is `isAllLocations = true` (`All India`).
  - `LocationService.detectUserLocation()` queries `https://ipwho.is/` (4-second timeout); if that fails or lacks city/region, falls back to `https://ipapi.co/json/` (3-second timeout); if both fail, returns `LocationService.defaultLocation` (`Hyderabad, Telangana`).
  - Selected preference is saved to `SharedPreferences` keys `saved_is_all_locations`, `saved_user_city`, and `saved_user_state`, and restored automatically on app startup in `_loadSavedLocationPreference()`.
  - City matching in `filteredListings` checks whether `booking.location.toLowerCase()` contains either `userLocation.city.toLowerCase()` or `userLocation.state.toLowerCase()`.
- **Frontend implementation:** `lib/views/feed/widgets/location_picker_modal.dart` (`LocationPickerModal`, `_LocationPickerContent`), `lib/services/location_service.dart` (`LocationItem`, `LocationService`), `lib/providers/marketplace_provider.dart` (`autoDetectUserLocation`, `setUserLocation`, `setAllLocations`, `_loadSavedLocationPreference`, `_saveLocationPreference`).
- **Backend implementation:** External HTTPS GET to `ipwho.is` / `ipapi.co`; local device persistence via `SharedPreferences`.

---

### F-16: Ad Detail Page & Direct Deep-Link Resolution (`/ad?id=...`)
- **What it does:** Renders the full listing detail page—including multi-photo carousel, pricing & deposit breakdown, event date, host summary, share button, description, cancellation reason, owner Edit/Delete controls, seller profile link, and contact CTAs—and resolves direct shared links (`/ad?id=<uuid>`).
- **Exact user flow:**
  1. User taps a `ListingCard` (or opens a direct URL `https://resalehub.in/ad?id=<id>`).
  2. When opened via direct URL, `AdPageResolver` shows `"Loading Ad Details..."` while calling `MarketplaceProvider.getOrFetchListing(id)`:
     - If found, renders `BookingDetailScreen(listing: listing)`.
     - If missing or deleted, renders `"Listing Not Found or Removed"` with a `"Return to Marketplace"` button.
  3. Inside `BookingDetailScreen`:
     - App bar shows Back button, `ResaleHub` home link, Share icon, and—if `authProvider.currentProfile?.id == listing.sellerId` (`isOwner`)—inline `"Edit Ad"` and `"Delete Listing"` buttons.
     - Body shows `_ListingPhotoCarousel`, category badge, title, blue location badge, clickable seller row (logged-in users only), pricing summary box (`Original Booking Price:`, `Seller Deposit:`, `Resale Asking Price:`, `"Save $X off original"`), `Event Date` & `Host / Provider` info tiles, `"Share This Deal with Friends"` button, `Description & Booking Inclusions`, `Reason for Reselling`, and either the guest login card or the `Direct Contact & Verification` section (`Chat with Seller` + `Contact Service Provider / Host`).
- **Business rules, validations, and edge cases:**
  - `BookingDetailScreen` watches `MarketplaceProvider.allListings` by ID (`liveListing`) so edits made in `EditListingScreen` reflect immediately upon popping back without re-opening the ad.
  - Fallback description text if seller left description blank: `'Original confirmed reservation available for immediate transfer. Contact the seller or host directly to verify booking details, inclusions, and guest name change process.'`
  - Fallback cancellation reason if blank: `'Change of plans'`.
- **Frontend implementation:** `lib/views/detail/booking_detail_screen.dart` (`BookingDetailScreen`), `lib/views/navigation/page_route_resolvers.dart` (`AdPageResolver`), `lib/providers/marketplace_provider.dart` (`getOrFetchListing`).
- **Backend implementation:** Guests: `SELECT ... FROM public.public_resale_listings WHERE id = <id>`. Authenticated users: `SELECT ..., profiles!resale_listings_seller_id_fkey(full_name) FROM public.resale_listings WHERE id = <id>`.

---

### F-17: OLX-Style Full-Screen Photo Lightbox Popup (Zoom, Keyboard Shortcuts, & Thumbnail Strip)
- **What it does:** Opens a dark full-screen lightbox popup when clicking any photo (or the `1/N` / `View Photo` badge) on `BookingDetailScreen`, supporting uncropped viewing, pinch/scroll zoom (`1x`–`4x`), prev/next arrows, keyboard navigation, and a clickable bottom thumbnail filmstrip.
- **Exact user flow:**
  1. On `BookingDetailScreen`, user swipes or clicks arrows on the `280px`-tall `_ListingPhotoCarousel` (with dot indicators and `1/N` counter).
  2. User clicks the photo itself or the bottom-right `1/N` / `View Photo` badge.
  3. `_OlxPhotoLightboxDialog` opens over a `92%`-opacity black backdrop starting at the clicked photo index.
  4. User views the full uncropped photo (`BoxFit.contain`), zooms in/out via `InteractiveViewer` (`1.0x` to `4.0x`), navigates via left/right chevron buttons, swipe/mouse drag, bottom `64×48` thumbnail strip, or desktop keyboard `ArrowLeft` / `ArrowRight`.
  5. User closes the popup via the top-right `✕` (`Close`) button, pressing `Escape`, or clicking the dark backdrop outside the image; the inline carousel syncs to the last viewed photo index.
- **Business rules, validations, and edge cases:**
  - Supports touch, mouse, and trackpad drag across Web and mobile via `ScrollConfiguration.copyWith(dragDevices: ...)`.
  - Gracefully falls back to legacy single `image_url` or a stock hotel image via `Booking.galleryImages` when `image_urls` is empty.
- **Frontend implementation:** `lib/views/detail/booking_detail_screen.dart` (`_ListingPhotoCarousel`, `_OlxPhotoLightboxDialog`), `lib/models/booking.dart` (`galleryImages`).
- **Backend implementation:** Loads public image URLs served from Supabase Storage bucket `listing-images`.

---

### F-18: Host / Service Provider Verification Contact Modal (Masked Phone Reveal, Call, WhatsApp, & Google Maps)
- **What it does:** Gives logged-in buyers a dedicated verification popup for the hotel/venue/service host with anti-scraping phone masking (`Show Number`), auto-copy to clipboard, pre-filled WhatsApp inquiry deep link, direct phone dialer link, and Google Maps property link.
- **Exact user flow:**
  1. Logged-in user opens `BookingDetailScreen` and taps `"Contact Service Provider / Host"`.
  2. `"Host & Service Provider Details"` dialog opens showing provider name, category badge, masked phone number (first 5 characters + `•••••`, or `+91 ••••• •••••`), property location, booking summary (`Listing Title`, `Original Booker`, `Reservation Date`), `"Close"`, `"Google Maps"`, and `"Show Number"`.
  3. User taps `"Show Number"` (or inline `"Show"`):
     - Full phone number is revealed in the dialog, copied to clipboard automatically, and confirmed via SnackBar `"Host Phone Number: <phone> (Revealed & Copied!)"`.
     - Inline WhatsApp & Copy icon buttons appear, and bottom action buttons expand to `"WhatsApp"` and `"Call Host"`.
  4. Tapping `"WhatsApp"` formats 10-digit Indian numbers with country prefix `91` and opens `https://wa.me/<digits>?text=...` with a pre-filled inquiry message naming the booking title and formatted event date.
  5. Tapping `"Call Host"` launches `tel:<digits>`.
  6. Tapping `"Google Maps"` validates `booking.mapUrl` (prepending `https://` if missing) and opens it externally; if no link was supplied by the seller, shows SnackBar `"No Google Maps link was provided for this ad."`
- **Business rules, validations, and edge cases:**
  - Entire contact section is hidden from unauthenticated guests (and `provider_phone` / `map_url` are empty strings in `public_resale_listings`).
  - Fallback display string if an older listing has an empty `providerPhone`: `'+91 98765 43210'`.
- **Frontend implementation:** `lib/views/detail/booking_detail_screen.dart` (`_showProviderContactDialog`, `_openWhatsApp`, `_openGoogleMaps`).
- **Backend implementation:** Reads `provider_name`, `provider_phone`, and `map_url` from `public.resale_listings` (authenticated `SELECT` RLS policy).

---

### F-19: Social Ad Sharing & Clipboard Link Modal (`ShareAdModal`)
- **What it does:** Generates a clean deep link to any listing (`/ad?id=<listingId>`) with a pre-formatted promotional summary (title, asking price in `₹`, Rupee & percentage savings, location, event date) and shares via WhatsApp, Telegram, Facebook, X (Twitter), Email, or 1-tap clipboard copy.
- **Exact user flow:**
  1. User taps the share icon on a `ListingCard`, `BookingDetailScreen` app bar, `"Share This Deal with Friends"` button, or `MyAdsScreen` (`Share Ad`).
  2. `ShareAdModal.show` opens a centered `Dialog` on screens `>= 600px` or a rounded bottom sheet on `< 600px`.
  3. Modal previews the ad thumbnail, title, asking price, `% OFF` badge, and location, followed by `SHARE VIA` buttons (`WhatsApp`, `Telegram`, `Facebook`, `X (Twitter)`, `Email`) and `PAGE LINK` with a `"Copy"` button.
  4. Tapping `"Copy"` writes the URL to system clipboard, closes the modal, and shows SnackBar `"✓ Ad link copied to clipboard!"`.
- **Business rules, validations, and edge cases:**
  - On Web (`kIsWeb`), share URL uses `Uri.base.origin` (`$origin/ad?id=${listing.id}`) so both `https://resalehub.in` and local previews generate matching links.
  - On Android/iOS (`!kIsWeb`), share URL always uses production domain `https://resalehub.in/ad?id=${listing.id}`.
- **Frontend implementation:** `lib/views/common/share_ad_modal.dart` (`ShareAdModal`).
- **Backend implementation:** None (deep links resolve via `AdPageResolver` against Supabase on open).

---

### F-20: Create Resale Listing (`Post Free Ad`) & Form Validation Suite
- **What it does:** Enables logged-in users to publish a new discounted booking resale ad with real-time discount percentage calculation, IP/quick-chip location selection, date picker bounds, and strict client + provider + DB validations.
- **Exact user flow:**
  1. Logged-in user clicks `"+ Post Free Ad"` (desktop), `"Post Ad"` (mobile dock), or `"+ Post New Ad"` / `"Publish Your First Ad"` (`MyAdsScreen`).
  2. `CreateListingScreen` opens with three structured sections:
     - `1. Basic Listing Information`: `Category` dropdown (`Hotels`, `Venues`, `Photography`, `Catering`, `Gyms`, `Events`, `Others`) and `Listing Title`.
     - `2. Service Provider & Host Details`: `Property / Service Name *`, `Host / Provider Contact Phone *`, `Location (City / State / Area)` (with `"Auto-Detect"` IP geolocation button, quick-pick Indian city chips, and free-text field), `Google Maps Location Link (Optional)`, and `Event / Reservation Date` calendar picker.
     - `3. Pricing & Savings`: `Deposit Paid (₹)`, `Original Total Price (₹)`, `Your Resale Price (₹)` (with live calculated discount badge `You offer X% OFF`), `Detailed Description & Inclusions`, `Reason for Reselling`, and `Listing Photos (Optional — up to 5)`.
  3. User clicks `"Publish Resale Ad"`.
  4. Form validates all fields, processes/watermarks/uploads selected photos (if any), inserts the listing row into `public.resale_listings`, prepends the new `ResaleListing` to `MarketplaceProvider.allListings`, shows `"✓ Listing posted successfully!"`, and pops back.
- **Business rules, validations, and edge cases:**
  - `Listing Title`: required (`"Title is required"`).
  - `Property / Service Name`: required (`"Property / Service name is required"`).
  - `Host / Provider Contact Phone`: required (`"Host / Provider phone number is required"`), max 20 chars; stripping spaces, `-`, `(`, `)`, `+` must match `^\d{7,15}$` (`"Enter a valid phone number (7–15 digits)"`).
  - `Location`: required (`"Location is required"`).
  - `Event / Reservation Date`: defaults to `DateTime.now() + 14 days`; date picker enforces `firstDate: DateTime.now()` and `lastDate: DateTime.now() + 365 days`; `MarketplaceProvider.createListing` enforces `eventDate.isAfter(DateTime.now())` (`"Event date must be in the future."`).
  - `Deposit Paid (₹)`: required (`"Required"`), `>= 0` (`"Must be >= 0"`), `<= originalPrice` (`"Cannot exceed total price"`).
  - `Original Total Price (₹)`: required (`"Required"`), `> 0` (`"Must be > 0"`).
  - `Your Resale Price (₹)`: required (`"Required"`), `> 0` (`"Must be > 0"`), strictly `< originalPrice` (`"Must be less than original (₹...)"`).
  - `Detailed Description & Inclusions`: optional, `maxLength: 500`.
  - `Reason for Reselling`: required (`maxLength: 200`), enforced inline by form validator `"Reason for reselling is required"` before any Storage uploads begin, and double-checked in `MarketplaceProvider.createListing`.
  - Double-submit & rollback protection: `_isUploading = true` disables the submit button during upload/save; if DB insertion fails after photos were uploaded, `StorageService.deleteListingImages(uploadedUrls)` automatically deletes the uploaded photos to prevent orphaned Storage files.
- **Frontend implementation:** `lib/views/seller/create_listing_screen.dart` (`CreateListingScreen`), `lib/providers/marketplace_provider.dart` (`createListing`, `addListing`).
- **Backend implementation:** `INSERT INTO public.resale_listings` (with schema fallback if optional columns are absent), guarded by RLS policy `"Sellers insert own listings"` (`FOR INSERT TO authenticated WITH CHECK (auth.uid() = seller_id)`).

---

### F-21: Multi-Photo Picker (Up to 5), Cover Selector, Client-Side Compression, & Bottom-Right Watermark
- **What it does:** Lets sellers select up to 5 raw photos (up to 10 MB each) from gallery or camera, pick which thumbnail serves as the Cover image, remove individual photos, and silently resize (`<= 1280px`), bake a permanent plain-text semi-transparent `"ResaleHub"` watermark in the bottom-right corner, and compress each image to `~80–175 KB` JPEG before uploading to Supabase Storage.
- **Exact user flow:**
  1. In `CreateListingScreen` or `EditListingScreen`, user taps the photo upload zone (`"Click to select up to 5 photos"`, counter `0/5 photos`).
  2. On Web / wide screens (`>= 600px`), native multi-file selector (`pickMultiImage`) opens directly; on mobile (`< 600px`), a bottom sheet offers `"Choose from Gallery (up to N)"` or `"Take Photo with Camera"`.
  3. Selected thumbnails appear with `"Cover"` badge on index `0`, `"Set Cover"` button on indices `1..4`, remove (`✕`) button on every thumbnail, and an `"Add Photo"` tile while count `< 5`.
  4. Tapping `"Set Cover"` on any thumbnail moves it to index `0` so it becomes both `resale_listings.image_url` (backward-compatible cover column) and `image_urls[0]`.
  5. On submit, each new photo displays progress (`"Optimizing & uploading i/N..."`), runs through `ImageProcessingService.processAndWatermark`, and uploads via `StorageService.uploadListingImageBytes` to `listing-images/{userId}/{uuid}.jpg`.
- **Business rules, validations, and edge cases:**
  - Maximum `5` photos per listing: selecting more than remaining slots caps at 5 and shows `"Maximum 5 photos per listing reached."`; tapping add when already at 5 shows `"You can attach up to 5 photos per listing."`
  - Raw input size limit: `10 MB` (`ImageProcessingService.maxRawFileSizeBytes`); files `> 10 MB` are skipped individually with SnackBar `"<N> photo(s) exceeded the 10 MB raw file limit and were skipped."`
  - Processed output size limit in `StorageService.uploadListingImageBytes`: `5 MB` (`ArgumentError`).
  - Image processing pipeline (`ImageProcessingService`):
    1. `img.bakeOrientation` normalizes smartphone EXIF rotation so portrait photos never turn sideways.
    2. Proportional downscale to max `1280px` width/height (never upscales smaller images); converts 1-channel/palette images to 3-channel RGB.
    3. Renders `'ResaleHub'` using `img.arial48` in a scratch RGBA canvas, crops exact glyph bounds, downscales smoothly (`Interpolation.linear`) to `~11.5%` of image width (clamped `84px..148px`), and alpha-blends strictly in the bottom-right corner (`marginX: 14..24px`, `marginY: 12..20px`) as plain semi-transparent white letters (`56%` opacity) with a soft `1px` dark shadow (`30%` opacity) and **no background box**.
    4. Encodes JPEG at `75%` quality, stepping down to `64%` quality if output exceeds `175 KB`.
  - Runs inside a background `Isolate` (`compute`) on Android/iOS and yields a `16ms` UI frame on Web so loading indicators stay smooth.
  - If no photos are uploaded, `MarketplaceProvider` assigns a default HTTPS stock hotel cover URL (`_defaultImageUrl`).
- **Frontend implementation:** `lib/services/image_processing_service.dart`, `lib/services/storage_service.dart` (`uploadListingImageBytes`), `lib/views/seller/create_listing_screen.dart`, `lib/views/seller/edit_listing_screen.dart`.
- **Backend implementation:** Supabase Storage public bucket `listing-images` (`INSERT` policy for `authenticated`, public `SELECT`), columns `image_url TEXT` and `image_urls TEXT[]` on `public.resale_listings`.

---

### F-22: Seller Ads Dashboard (`My Listed Ads`), Edit Listing, & Orphaned Storage Cleanup
- **What it does:** Provides sellers a dedicated dashboard (`My Ads`) to view, share, edit, or delete all their published ads, and cleans up removed photos from Supabase Storage after edits succeed.
- **Exact user flow:**
  1. Logged-in user opens `My Ads` (`MyAdsScreen`).
  2. If user has `0` ads, displays empty state `"You have not published any resale ads yet."` with `"Publish Your First Ad"` CTA.
  3. Otherwise, lists all ads where `listing.sellerId == currentProfile.id` with thumbnail, category chip, discount badge, title, location, event date, asking/original price, and action controls (`View`, `Share Ad`, `Edit Ad`, `Delete Ad` on desktop; `⋮` `"Ad options"` bottom sheet on mobile).
  4. Tapping `"Edit Ad"` (also available directly on `BookingDetailScreen` for owners) opens `EditListingScreen` pre-populated with all existing fields and existing uploaded photos (skipping the stock Unsplash placeholder so photo count starts at `0/5` if the seller never uploaded custom photos).
  5. Seller modifies fields, reorders cover photo, removes existing photos, or adds new photos, then taps `"Save & Update Ad"`.
  6. New photos are watermarked & uploaded, `MarketplaceProvider.updateListing` updates the DB row and local cache, removed existing Storage URLs are deleted via `StorageService.deleteListingImages`, SnackBar `"✓ Ad updated successfully!"` appears, and screen pops.
- **Business rules, validations, and edge cases:**
  - `EditListingScreen` enforces inline `validator` on `Reason for Reselling` (`"Reason is required"`) in addition to all title, host, phone, location, deposit, original price, and resale price (`"Must be less than original price"`) validators.
  - Note on event date during edits: `EditListingScreen` date picker allows keeping an existing date (uses `firstDate: listing.booking.eventDate.isBefore(now) ? listing.booking.eventDate : now`), and `MarketplaceProvider.updateListing` does not reject unchanged near-term dates.
  - Storage cleanup safety: Existing photos removed during editing are deleted from `listing-images` **only after** the database `UPDATE` succeeds; if the `UPDATE` fails, newly uploaded photos from that attempt are rolled back instead.
- **Frontend implementation:** `lib/views/my_ads/my_ads_screen.dart` (`MyAdsScreen`), `lib/views/seller/edit_listing_screen.dart` (`EditListingScreen`, `_EditablePhotoSlot`), `lib/providers/marketplace_provider.dart` (`userListings`, `updateListing`), `lib/services/storage_service.dart` (`isManagedListingImageUrl`, `deleteListingImages`).
- **Backend implementation:** `UPDATE public.resale_listings ... WHERE id = listingId AND seller_id = sellerId` (RLS `"Sellers update own listings"` + column-level `UPDATE` grants), Storage `DELETE` on `listing-images` (RLS `"Users delete own listing images"` enforcing `(storage.foldername(name))[1] = auth.uid()::text`).

---

### F-23: Delete Listing with OLX-Style Exit-Reason Survey Dialog
- **What it does:** Prompts sellers to pick a structured reason before permanently removing an ad from the marketplace and deleting all of its associated Storage images.
- **Exact user flow:**
  1. Seller clicks `"Delete Ad"` in `MyAdsScreen` or `"Delete Listing"` in `BookingDetailScreen`.
  2. `DeleteAdDialog.show` opens `"Delete Listing"` displaying an ad preview card and 5 selectable reason cards under `"Why are you deleting this advertisement?"`:
     - `"Sold / Transferred on ResaleHub"`
     - `"Sold / Transferred outside ResaleHub"`
     - `"Plans changed — Using the booking myself"`
     - `"Cancelled / Refunded by hotel or provider"`
     - `"Mistake in listing / Want to modify & re-post"`
     - `"Other reason"` (reveals free-text input `"Please specify the reason..."` when selected)
  3. `"Confirm & Delete Ad"` stays disabled until a reason radio card is selected.
  4. Seller taps `"Confirm & Delete Ad"`: `MarketplaceProvider.deleteListing` deletes the row from `public.resale_listings`, removes it from local memory, batch-deletes all gallery images from Supabase Storage `listing-images`, and shows `"✓ Listing successfully deleted from the marketplace."` (or `"✓ Listing successfully deleted."` from detail screen, popping back to feed).
- **Business rules, validations, and edge cases:**
  - Note: Currently `DeleteAdDialog` has 6 reason entries in `_reasons` (`sold_resalehub`, `sold_elsewhere`, `plans_changed_keeping`, `booking_cancelled`, `repost_modify`, `other`); the selected reason is logged via `debugPrint` before hard-deleting the row (not persisted to an analytics table yet — noted in Section 8).
  - Non-Supabase stock image URLs are ignored safely by `StorageService.deleteListingImages`.
- **Frontend implementation:** `lib/views/my_ads/widgets/delete_ad_dialog.dart` (`DeleteAdDialog`), `lib/providers/marketplace_provider.dart` (`deleteListing`), `lib/services/storage_service.dart` (`deleteListingImages`).
- **Backend implementation:** `DELETE FROM public.resale_listings WHERE id = listingId AND seller_id = sellerId` (RLS `"Sellers delete own listings"`), Storage `DELETE` on `listing-images`.

---

### F-24: Private 1-to-1 Buyer-Seller Chat, Optimistic Messaging, & Message/Thread Deletion
- **What it does:** Provides isolated, real-time 1-to-1 messaging threads between each interested buyer and a listing's seller (`threadId = "{listingId}_{buyerId}"`), with optimistic message rendering, live Supabase Realtime streaming, message starring, single-message deletion, full-thread clearing, and conversation deletion.
- **Exact user flow:**
  1. **Starting a chat (Buyer):** On `BookingDetailScreen`, logged-in buyer taps `"Chat with Seller"`. (If the seller taps it on their own ad, SnackBar `"This is your own listing."` blocks self-chat.) `ChatDetailScreen` opens for `threadId = "${listing.id}_$currentUserId"`.
  2. **Viewing all threads (`My Chats` / `Chats`):** `ChatsListScreen` loads all threads where the user is `buyer_id` / `sender_id` OR owns the listing (`ad_id IN myListingIds`), resolves counterparty names from `profiles`, displays `"Buyer Enquiries"` (if user owns listings) or `"My Conversations"`, and shows unread count badges and relative timestamps.
  3. **Sending & streaming messages:** Inside `ChatDetailScreen`, user types in `"Message <otherUserName>..."` and sends. `TransferProvider.sendMessage` appends an optimistic message immediately and persists via `ChatService.insertMessage`, while `ChatService.streamMessages(threadId)` streams live updates from Supabase Realtime with date dividers (`Today`, `Yesterday`, `MMM d, yyyy`).
  4. **Message actions:** Tapping/long-pressing a message opens a bottom sheet with `"Star Message"` / `"Unstar Message"` (local session star indicator) and—for the sender's own messages (`isMe`)—`"Delete Message"` (calls `ChatService.deleteMessage(msg.id)`).
  5. **Clearing / deleting thread:** From `ChatDetailScreen` top-right menu → `"Delete All Messages"` → `"Delete All"` deletes all messages in `threadId`; or from `ChatsListScreen` `⋮` menu → `"Delete Conversation"` → `"Delete"` deletes the thread and shows `"Conversation deleted"`.
- **Business rules, validations, and edge cases:**
  - Blank / whitespace-only messages are ignored (`text.trim().isEmpty`).
  - `ChatService.insertMessage` attaches `listing_id` UUID column when `listingId` matches UUID format, alongside `ad_id` (text), `thread_id`, `buyer_id`, `sender_id`, `sender_name`, `sender_role`, and `message`.
  - Multiple buyers inquiring on the same listing receive completely separate `threadId`s (`{adId}_{buyerB}` vs `{adId}_{buyerC}`) enforced both by `thread_id` filtering and Postgres RLS.
- **Frontend implementation:** `lib/views/chats/chats_list_screen.dart` (`ChatsListScreen`), `lib/views/chats/chat_detail_screen.dart` (`ChatDetailScreen`), `lib/views/navigation/page_route_resolvers.dart` (`ChatPageResolver`), `lib/providers/transfer_provider.dart` (`TransferProvider`), `lib/services/chat_service.dart` (`ChatService`), `lib/models/transfer_chat.dart` (`TransferChatMessage`).
- **Backend implementation:** Table `public.transfer_chats` (in `supabase_realtime` publication), RLS policies `"Participants read own chat threads"`, `"Participants send own chat messages"`, and `"Participants delete own chat messages"`.

---

### F-25: Unread Message Badges, Realtime + 15s Polling Fallback, Heads-Up Banner Alerts, & Notification Toggle
- **What it does:** Tracks unread message counts per private thread across sessions, displays red badges on `My Chats` / `Chats`, pops an animated top heads-up banner with haptics/sound and a 1-tap `"Reply"` button when new messages arrive, and provides an on/off toggle in Account Settings.
- **Exact user flow:**
  1. When a user logs in, `AuthGate` initializes `ChatNotificationProvider.init(userId, ...)`.
  2. `ChatNotificationProvider` loads saved `chat_last_seen_<threadId>` timestamps and `notifications_enabled` from `SharedPreferences`, subscribes to Supabase Realtime `INSERT` events on `transfer_chats`, and starts a 15-second periodic polling fallback (`Timer.periodic(Duration(seconds: 15))`) so mobile devices never miss messages after WebSocket drops.
  3. When a message sent by someone else arrives in a thread involving the user:
     - If that thread is currently open (`_currentOpenThreadId == threadId`), `markAsRead(threadId)` updates `lastSeen` immediately with no distracting banner.
     - Otherwise, `_unreadCounts[threadId]` increments (updating navbar/dock red badges) and—if `notificationsEnabled == true`—`InAppNotificationService.showNotification` slides down a green floating overlay banner (`NOW`, sender name, message preview, `"Reply"` button, `"Dismiss"` `✕`, swipe-up to dismiss, auto-dismiss after 5 seconds) with medium haptic impact and click sound.
  4. Tapping the banner navigates directly to `/chat?id=<adId>` (`ChatPageResolver`).
  5. In `ProfileAccountScreen` → `Notifications` card, toggling `"In-App Message Alerts"` off pauses banners and stops the polling timer; toggling on (with a rationale confirmation dialog `"Enable Notifications"` on Android) persists `true` and restarts polling.
- **Business rules, validations, and edge cases:**
  - `_notifiedMessageIds` deduplicates message IDs so Realtime + 15-second polling never show duplicate banners for the same message.
  - On first load (`isFirstLoad: true`), existing unread messages populate badge counts silently without firing old notification banners.
- **Frontend implementation:** `lib/providers/chat_notification_provider.dart` (`ChatNotificationProvider`), `lib/services/in_app_notification_service.dart` (`InAppNotificationService`, `_InAppNotificationWidget`), `lib/views/profile/profile_account_screen.dart` (`_NotificationSettingsCard`).
- **Backend implementation:** Supabase Realtime Postgres Changes (`PostgresChangeEvent.insert` on `public.transfer_chats`) + REST `SELECT ... FROM public.transfer_chats ORDER BY created_at DESC LIMIT 100` (filtered automatically to user's threads by RLS); Android permissions `POST_NOTIFICATIONS` and `VIBRATE` in `AndroidManifest.xml`.

---

### F-26: Account Profile, Avatar Upload, Public Member Profile, Permanent Account Deletion, & Legal/Support Pages
- **What it does:** Displays the signed-in user's account profile (including saved mobile number), uploads/overwrites profile avatars, opens interactive safety/verification/support dialogs, renders public seller profiles (`Member Profile`) with non-custodial badges, executes permanent store-compliant account & data deletion (`Delete Account`), and serves standalone Privacy Policy, Terms of Use, and Support contact modals.
- **Exact user flow:**
  1. **My Account (`ProfileAccountScreen`):** Shows user avatar (or colored initial circle), `fullName`, `email`, saved `phone` (when present), colored `Role: ...` badge, `Member Since` (`MMMM yyyy`), `"Change Profile Photo"` button, wired informational tiles (`Direct Handover & Safety Guide`, `Service Provider Verification`, `Help & Support`) opening dialogs with quick links to `/privacy.html`, `/terms.html`, and `mailto:support@resalehub.in`, `Notifications` toggle card, `"Sign Out"`, and `"Delete Account"`.
  2. **Avatar Upload:** Tapping the camera badge or `"Change Profile Photo"` picks an image (`maxWidth: 800`, `imageQuality: 85`; gallery directly on Web/wide screens, Camera vs Gallery sheet on mobile), uploads to `avatar-images/{userId}/avatar.<ext>` with `upsert: true` and cache-busting `?t=<epoch>` query string, updates `profiles.avatar_url`, and shows `"Profile picture updated!"`.
  3. **Public Seller Profile (`PublicProfileScreen`):** Tapping the seller row on `BookingDetailScreen` opens `Member Profile`, showing seller avatar/initial, role badge, `Member Since`, `Active Ads` count, non-custodial badges (`Direct P2P Member`, `Verify with Host Directly`), `Account Registered On`, and clickable cards (priced in `₹`) for all active ads by that seller.
  4. **Permanent Delete Account:**
     - User taps `"Delete Account"` in `ProfileAccountScreen`.
     - Confirmation dialog warns that profile, active listings, uploaded photos, and chat history will be permanently deleted, and requires typing `DELETE` (case-insensitive) to enable `"Delete Forever"`.
     - `AuthProvider.deleteAccount` deletes the user's listing images from `listing-images`, deletes `avatar.{jpg,jpeg,png,webp}` from `avatar-images`, invokes RPC `public.delete_own_account()`, logs out locally, resets notifications, reloads the guest feed, and displays `"Your account and data have been permanently deleted."`
  5. **Legal & Support Links (`MarketplaceFooter`):**
     - `Privacy Policy` → opens `/privacy.html` (`web/privacy.html`).
     - `Terms of Use` → opens `/terms.html` (`web/terms.html`).
     - `Delete Account Info` → opens `/privacy.html#delete-account` (satisfies Google Play Data Safety web deletion link requirement).
     - `Support`, social buttons, and `App Store` / `Google Play` badges open clean informational dialogs (`support@resalehub.in`).
- **Business rules, validations, and edge cases:**
  - Avatar file limit in `StorageService.uploadAvatarBytes`: `5 MB`, allowed extensions `jpg`, `jpeg`, `png`, `webp` (defaults to `jpg`).
  - `public.delete_own_account()` is `SECURITY DEFINER` (`SET search_path = public, auth`) with `EXECUTE` revoked from `PUBLIC` and `anon` and granted strictly to `authenticated`; it verifies `auth.uid() IS NOT NULL`, cleans optional `public.transactions` rows dynamically (`to_regclass`), deletes all `transfer_chats` involving the user or their listings, deletes `resale_listings` (cascading any `listing_reports`), `profiles` (cascading any reports submitted by the user), and finally `auth.users`.
- **Frontend implementation:** `lib/views/profile/profile_account_screen.dart`, `lib/views/profile/public_profile_screen.dart`, `lib/views/feed/widgets/marketplace_footer.dart`, `lib/providers/auth_provider.dart` (`updateAvatar`, `deleteAccount`), `lib/services/storage_service.dart` (`uploadAvatarBytes`, `deleteUserAvatar`), `web/privacy.html`, `web/terms.html`.
- **Backend implementation:** Table `public.profiles`, Storage bucket `avatar-images` (RLS `"Users delete own avatars"`), RPC `public.delete_own_account()`.

---

### F-27: App-Store-Compliant In-App Report Listing Flow (`ReportAdDialog` & `public.listing_reports`)
- **What it does:** Lets buyers and visitors flag scam, misleading, expired, or inappropriate listings directly inside `BookingDetailScreen` (satisfying Apple App Store Guideline 1.2 User-Generated Content and Google Play UGC moderation requirements).
- **Exact user flow:**
  1. On `BookingDetailScreen` for any listing not owned by the current user (`!isOwner`), user taps the top-right `"Report Listing"` flag icon or the `"Report Listing"` button below `"Share This Deal with Friends"`.
  2. If the user is browsing as a Guest, `requireLogin(context)` opens `AuthScreen(popOnLogin: true)` first, then automatically proceeds once signed in.
  3. `ReportAdDialog.show` presents 6 selectable reasons:
     - `"Fake or already-used booking"`
     - `"Host phone number doesn't match official venue"`
     - `"Seller demanding advance payment before host verification"`
     - `"Spam, duplicate, or expired listing"`
     - `"Inappropriate content"`
     - `"Other"`
  4. User optionally enters up to `300` characters of additional details and taps `"Submit Report"`.
  5. Row inserts into `public.listing_reports`, dialog closes, and green SnackBar confirms `"Thank you. Your report has been submitted for review."`
- **Business rules, validations, and edge cases:**
  - Self-report guard: Report buttons are hidden when `isOwner == true`, and if a guest logs into the listing owner's account mid-flow, `_handleReportListing` blocks submission with `"You cannot report your own listing."`
  - Duplicate report constraint: `UNIQUE (listing_id, reporter_id)` prevents spam reports; PostgreSQL unique-violation (`23505`) errors are caught cleanly by `ReportAdDialog.isDuplicateReportError` and surfaced as `"You have already reported this listing."`
  - Account deletion safety: Both `listing_id` (`REFERENCES public.resale_listings(id) ON DELETE CASCADE`) and `reporter_id` (`REFERENCES public.profiles(id) ON DELETE CASCADE`) cascade automatically when `public.delete_own_account()` deletes a user.
- **Frontend implementation:** `lib/views/detail/widgets/report_ad_dialog.dart` (`ReportAdDialog`), `lib/views/detail/booking_detail_screen.dart` (`_handleReportListing`).
- **Backend implementation:** Table `public.listing_reports` (`REVOKE ALL FROM PUBLIC, anon`; `GRANT SELECT, INSERT TO authenticated`; RLS policies `"Users insert own listing reports"` and `"Users view own listing reports"` enforcing `auth.uid() = reporter_id` in `supabase/migrations/20261213_profile_phone_and_listing_reports.sql`).

---

## 5. Database, RLS, Storage & RPC Reference

### 5.1 PostgreSQL Custom Enum Types
| Enum Name | Defined Values across Migrations | Used By |
|---|---|---|
| `public.user_role` | `'buyer'`, `'seller'`, `'service_provider'` | `profiles.role`, `transfer_chats.sender_role` |
| `public.listing_status` | `'listed'`, `'sold'`, `'buyer_paid'`, `'provider_verified'`, `'transfer_completed'` *(initial migration also had `'active'`, `'pending_transfer'`, `'cancelled'`)* | `resale_listings.status` |
| `public.booking_category` *(legacy initial migration)* | `'Hotels'`, `'Venues'`, `'Photography'`, `'Catering'`, `'Gyms'`, `'Events'` *(superseded by `TEXT` on `resale_listings.category` supporting `'Others'`)* | Legacy `bookings.category` |
| `public.transfer_step` *(legacy initial migration)* | `'listed'`, `'claimed'`, `'provider_verified'`, `'completed'` | Legacy `resale_listings.transfer_step` / `transfer_chats.action_trigger` |

### 5.2 Database Tables & Views Inventory

| Object | Type | Key Columns | Active RLS Policies & Grants (`20261210_production_rls_and_delete_account.sql`) | Linked Features |
|---|---|---|---|---|
| `public.profiles` | Table | `id` (`UUID PK REFERENCES auth.users ON DELETE CASCADE`), `full_name`, `email` (`UNIQUE`), `role` (`user_role DEFAULT 'buyer'`), `business_name`, `phone`, `avatar_url`, `created_at`, `updated_at` | `anon`: **REVOKED**. `authenticated`: `SELECT USING (true)` (`"Authenticated users can view profiles"`), `INSERT WITH CHECK (auth.uid() = id)` (`"Users insert own profile"`), `UPDATE USING/WITH CHECK (auth.uid() = id)` (`"Users update own profile"`, column grant on `full_name, business_name, phone, avatar_url`). | F-04, F-05, F-06, F-12, F-16, F-24, F-26 |
| `public.resale_listings` | Table | `id` (`UUID PK`), `seller_id` (`UUID REFERENCES profiles ON DELETE CASCADE`), `buyer_id` / `current_buyer_id`, `title`, `category`, `location`, `event_date`, `original_price`, `deposit_paid`, `resale_price`, `discount_percentage`, `provider_name`, `provider_phone`, `description`, `image_url`, `image_urls` (`TEXT[]`), `map_url`, `cancellation_reason`, `is_verified`, `status` (`DEFAULT 'listed'`), `view_count`, `created_at`, `updated_at` | `anon`: **REVOKED** (cannot query base table directly). `authenticated`: `SELECT USING (status::text = 'listed' OR seller_id = auth.uid())` (`"Authenticated users read listings"`), `INSERT WITH CHECK (auth.uid() = seller_id)` (`"Sellers insert own listings"`), `UPDATE USING/WITH CHECK (auth.uid() = seller_id)` (`"Sellers update own listings"` + explicit column-level `UPDATE` grant), `DELETE USING (auth.uid() = seller_id)` (`"Sellers delete own listings"`). | F-12, F-13, F-14, F-15, F-16, F-18, F-20, F-21, F-22, F-23, F-26 |
| `public.public_resale_listings` | View (`security_invoker = false`) | Exposes `status::text = 'listed'` rows from `resale_listings`, masking `provider_name` (`''`), `seller_id` (`NULL`), `provider_phone` (`''`), and `map_url` (`''`) whenever `auth.uid() IS NULL`. | `GRANT SELECT` to `anon, authenticated`. Provides true server-side guest contact masking while keeping `resale_listings` closed to `anon`. | F-02, F-03, F-12, F-16 |
| `public.transfer_chats` | Table *(Realtime enabled)* | `id` (`UUID PK`), `ad_id` (`TEXT`), `listing_id` (`UUID`, nullable), `thread_id` (`TEXT`, `"{ad_id}_{buyer_id}"`), `buyer_id` (`UUID REFERENCES profiles ON DELETE SET NULL`), `sender_id` (`UUID REFERENCES profiles`), `sender_name` (`TEXT`), `sender_role` (`user_role`), `message` (`TEXT`), `created_at` | `anon`: **REVOKED**. `authenticated`: `SELECT` (`"Participants read own chat threads"`), `INSERT` (`"Participants send own chat messages"`), and `DELETE` (`"Participants delete own chat messages"`) restricted strictly to `sender_id = auth.uid()`, `buyer_id = auth.uid()`, or the listing seller (`EXISTS (SELECT 1 FROM resale_listings rl WHERE rl.seller_id = auth.uid() AND rl.id::text = transfer_chats.ad_id)`). | F-24, F-25, F-26 |
| `public.listing_reports` | Table | `id` (`UUID PK`), `listing_id` (`UUID REFERENCES resale_listings ON DELETE CASCADE`), `reporter_id` (`UUID REFERENCES profiles ON DELETE CASCADE`), `reason` (`TEXT`), `details` (`TEXT`), `status` (`TEXT DEFAULT 'open'`), `created_at` (`TIMESTAMPTZ`), `UNIQUE (listing_id, reporter_id)` | `PUBLIC, anon`: **REVOKED**. `authenticated`: `INSERT WITH CHECK (auth.uid() = reporter_id)` (`"Users insert own listing reports"`), `SELECT USING (auth.uid() = reporter_id)` (`"Users view own listing reports"`). | F-26, F-27 |
| `public.bookings` | Legacy Table *(unused by current `lib/`)* | `id`, `title`, `category`, `provider_id`, `original_buyer_id`, `original_price`, `deposit_paid`, `event_date`, `location`, `proof_document_url`, `verification_status` | Created in initial migration `20260729000000_init_resale_marketplace.sql`; current app flattens booking columns directly onto `public.resale_listings` and synthesizes `Booking(id: 'b-$listingId', ...)` in memory. | None active (Section 8) |
| `public.transactions` | Legacy Table *(unused by current `lib/`)* | `id`, `listing_id` (`ON DELETE RESTRICT`), `buyer_id`, `seller_id`, `amount`, `escrow_status` | Created in initial migration; cleaned dynamically via `to_regclass('public.transactions')` inside `delete_own_account()` so FK constraints never block account deletion. | F-26 (cleanup only) |
| `public.notifications` | Unused Table *(schema only)* | `id`, `user_id`, `listing_id`, `type`, `title`, `body`, `is_read`, `created_at` | Defined in `schema.sql` / `schema_step2_tables.sql`; current app drives notifications directly from `public.transfer_chats` Realtime + polling (`ChatNotificationProvider`). | None active (Section 8) |

### 5.3 Triggers & RPC Functions
| Function / Trigger | Security Mode | Behavior | Linked Features |
|---|---|---|---|
| `public.handle_new_user()` on `AFTER INSERT ON auth.users` (`on_auth_user_created`) | `SECURITY DEFINER` | Automatically creates a `public.profiles` row (`role = 'buyer'`, `full_name` from `raw_user_meta_data->>'full_name'` or email fallback, `phone` from `raw_user_meta_data->>'phone'`) for every newly registered Supabase user. | F-04 |
| `public.handle_updated_at()` on `BEFORE UPDATE` (`profiles`, `resale_listings`) | `INVOKER` | Automatically updates `NEW.updated_at = NOW()`. | F-22, F-26 |
| `public.delete_own_account()` | `SECURITY DEFINER` (`SET search_path = public, auth`; `EXECUTE` granted **only** to `authenticated`) | Verifies `auth.uid() IS NOT NULL`, removes any legacy `transactions` rows, deletes user's `transfer_chats` (as sender, buyer, or listing seller), deletes user's `resale_listings` and `profiles` row, and deletes `auth.users` where `id = auth.uid()`. | F-26 |

### 5.4 Supabase Storage Buckets & Policies
| Bucket Name | Visibility & Limits | Object Path Convention | RLS Policies (`storage.objects`) | Linked Features |
|---|---|---|---|---|
| `listing-images` | Public read; `5 MB` client upload guard (`10 MB` raw input pre-compression); `jpg`/`jpeg`/`png`/`webp` | `{userId}/{uuid-v4}.jpg` | Public `SELECT`; `authenticated` `INSERT`; `authenticated` `DELETE` restricted to own folder `(storage.foldername(name))[1] = auth.uid()::text` (`"Users delete own listing images"`). | F-17, F-20, F-21, F-22, F-23, F-26 |
| `avatar-images` | Public read; `5 MB` limit; `jpg`/`jpeg`/`png`/`webp` (`upsert: true`) | `{userId}/avatar.{ext}` (served with `?t=<epoch>` cache-buster) | Public `SELECT`; `authenticated` `INSERT`/`UPDATE`; `authenticated` `DELETE` restricted to own folder `(storage.foldername(name))[1] = auth.uid()::text` (`"Users delete own avatars"`). | F-26 |

---

## 6. End-to-End Core Journeys

### Journey 1: Guest Discovery → Conversion → Host Verification & Private Seller Chat
1. **Guest Browse (F-02, F-12, F-14, F-15):** Visitor opens `https://resalehub.in`, filters `Hotels` (`/?category=Hotels`) and `Hyderabad`, opens an ad (`/ad?id=...`), and views full-screen zoomed watermarked photos in `_OlxPhotoLightboxDialog` (**F-17**). Host phone, map URL, and seller name remain masked in both UI and `public_resale_listings`.
2. **On-Demand Login (F-03, F-04/F-05):** Visitor clicks `"Log In / Sign Up"` on the ad detail page (`requireLogin` pushes `/login`). Visitor signs in or registers; `AuthScreen` pops automatically, `MarketplaceProvider` reloads unmasked `resale_listings` + `profiles`, and the exact same ad page immediately reveals the seller's name, `Chat with Seller`, and `Contact Service Provider / Host`.
3. **Host Verification (F-18):** Buyer taps `"Contact Service Provider / Host"`, clicks `"Show Number"` to reveal and copy the property front-desk phone, opens the property's Google Maps link, or launches a pre-filled WhatsApp/phone call to confirm reservation validity and guest-name transfer rules.
4. **Private 1-to-1 Negotiation (F-24, F-25):** Buyer taps `"Chat with Seller"`, sending an inquiry in thread `{listingId}_{buyerId}`. Seller receives an instant floating heads-up banner (`InAppNotificationService`) + red unread badge, taps `"Reply"`, and coordinates the booking handover privately.

### Journey 2: Seller Multi-Photo Listing Lifecycle (Publish → Edit → Exit Survey Delete)
1. **Publish (F-20, F-21):** Logged-in user clicks `"+ Post Free Ad"` (`/create-ad`), fills booking & host details, selects 4 raw smartphone photos (up to 10 MB each), taps `"Set Cover"` on photo #3 to make it the cover image, and clicks `"Publish Resale Ad"`. Each photo is EXIF-normalized, resized `<= 1280px`, stamped with a subtle bottom-right `"ResaleHub"` plain-text watermark, compressed to `~80–175 KB` JPEG, and uploaded to `listing-images/{userId}/...`.
2. **Manage & Edit (F-22):** Seller opens `My Ads` (`/my-ads`), clicks `"Edit Ad"` (`/edit-ad?id=...`), lowers the resale asking price, removes 1 old photo, adds 1 new photo, and clicks `"Save & Update Ad"`. Database updates first; the removed Storage object is then deleted cleanly.
3. **Handover Completion & Removal (F-23):** Once the reservation is reassigned and settled, Seller clicks `"Delete Ad"`, selects `"Sold / Transferred on ResaleHub"` in `DeleteAdDialog`, and confirms `"Confirm & Delete Ad"`. The row is removed from `resale_listings` and all remaining gallery photos are purged from `listing-images`.

### Journey 3: Browser & Mobile Back-Button Navigation Across Categories, Tabs, & Pages
1. User lands on `/` (`depth 0`), clicks `Hotels` (`/?category=Hotels`, `depth 1`) → switches to `Venues` (`/?category=Venues`, stays `depth 1`) → switches to `My Chats` (`/chats`, `depth 2`) → switches to `My Ads` (`/my-ads`, stays `depth 2`) → opens an ad (`/ad?id=...`, `depth 3`).
2. Clicking Browser Back once pops the ad back to `My Ads` (`depth 2`); clicking Back a second time returns directly to `Explore Deals` (`Venues`, `depth 1`); clicking Back a third time resets `Venues` to `All` deals (`/`, `depth 0`) without prematurely exiting the website (**F-11**).

### Journey 4: Password Recovery & Store-Compliant Account Deletion
1. **Password Reset (F-08):** User requests a reset link via `"Forgot Password?"`, opens the emailed link, lands automatically on `_PasswordRecoveryScreen` (`AuthChangeEvent.passwordRecovery`), sets a new password, and resumes browsing.
2. **Account Deletion (F-26):** User opens `Account` → `"Delete Account"`, types `DELETE`, and confirms `"Delete Forever"`. Client purges all owned listing photos and avatar files from Supabase Storage, calls `delete_own_account()` to erase chats, listings, profile, and `auth.users`, resets notifications, and returns to the guest home feed.

---

## 7. Environment Variables & Deployment Summary

### 7.1 Environment Variables (Names & Purpose Only — No Secrets)
| Variable Name | Where Stored | Required? | Purpose |
|---|---|---|---|
| `SUPABASE_URL` | Local gitignored `.env` / `--dart-define-from-file=.env` | **Required** | Base HTTPS endpoint of the Supabase project (`lib/main.dart`) |
| `SUPABASE_ANON_KEY` | Local gitignored `.env` / `--dart-define-from-file=.env` | **Required** | Public anonymous/publishable Supabase API key (`lib/main.dart`, enforced by Postgres RLS) |
| `SENTRY_DSN` | Local gitignored `.env` / `--dart-define-from-file=.env` | Optional | Sentry project DSN; when omitted/empty, Sentry runs in no-op `'development'` mode (`lib/main.dart`) |
| `SUPABASE_DB_URL` | GitHub Repo → Settings → Secrets and variables → Actions | Required for Nightly Backup | PostgreSQL Session Pooler URI consumed exclusively by `.github/workflows/db-backup.yml` |

### 7.2 Build, Preview, & Deployment Commands
- **Production Web Build (Mandatory Define Flag):**
  ```powershell
  flutter build web --release --dart-define-from-file=.env
  ```
  Outputs `build/web` (including `web/privacy.html`, `web/terms.html`, `web/_redirects`, and `web/manifest.json`).
- **Local Production Web Preview (`http://localhost:8080`):**
  ```powershell
  py serve.py
  ```
  Serves `build/web` with `.wasm` MIME types, `HEAD` support, `Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy` headers, and SPA fallback (`serve.py`).
- **Web Hosting & DNS:**
  - Hosted on **Netlify** project `resalehub-app` (`netlify.toml` publishes `build/web`, SPA rewrite `/* -> /index.html 200` with static file shadowing so `/privacy.html` and `/terms.html` resolve directly, plus `X-Frame-Options: DENY`, `X-XSS-Protection`, and `X-Content-Type-Options: nosniff` headers).
  - **Namecheap BasicDNS** for `resalehub.in`: `A` record `@ -> 75.2.60.5`, `CNAME` record `www -> resalehub-app.netlify.app`.
- **Android Build:**
  ```powershell
  flutter build apk --release --dart-define-from-file=.env --android-skip-build-dependency-validation
  ```
  Outputs `build/app/outputs/flutter-apk/app-release.apk` (`in.resalehub.app`).
- **Automated Nightly Database Backups:**
  - `.github/workflows/db-backup.yml` runs daily at `02:00 UTC` (`07:30 IST`) and via manual `workflow_dispatch`, installing `postgresql-client-17` and dumping `--schema=public --schema=auth --no-owner --no-acl` into a gzipped GitHub Actions artifact retained for 30 days.

---

## 8. Gaps & `[TBD]` List

Every item below reflects an actual code reference, dormant helper, or pending store/infrastructure configuration verified during repository inspection:

1. **Ad Deletion Survey Reason Not Stored in DB (`lib/views/my_ads/widgets/delete_ad_dialog.dart`):**
   - `DeleteAdDialog` collects a deletion reason (including custom `"Other reason"` text), `[TBD]` currently logs `finalReason` via `debugPrint` before hard-deleting the `resale_listings` row rather than archiving it in an analytics/audit table.
2. **Dormant / Unwired Code Paths in `lib/`:**
   - `AuthProvider.sendMagicLink(String email)` (`lib/providers/auth_provider.dart`): Implemented in provider, removed from `AuthScreen` UI by design.
   - `MarketplaceProvider.markAsSold(...)` & `markAsBought(...)` (`lib/providers/marketplace_provider.dart`): Implemented in provider (note: references `current_buyer_name` column which is not in `schema.sql`), `[TBD]` not wired to any UI button in `ChatDetailScreen` or `MyAdsScreen`.
   - `TriPartyChat` (`lib/views/detail/widgets/tri_party_chat.dart`), `TriPartyStatusStepper` (`lib/views/detail/widgets/tri_party_status_stepper.dart`), and `TransferProvider.claimSlot` / `providerApprove` / `completeTransfer` (`lib/providers/transfer_provider.dart`): Retained from earlier 3-party prototype and covered by unit/widget tests, `[TBD]` superseded in active UI by private 1-to-1 `ChatDetailScreen` + `Host & Service Provider Details` modal.
   - `MockDataService` (`lib/services/mock_data_service.dart`): Used only by unit/widget tests (`test/`), not by live production screens.
3. **Unused / Legacy Database Tables (`supabase/migrations/` & `schema.sql`):**
   - `public.bookings`, `public.transactions`, and `public.notifications` exist in SQL migration files `[TBD]` are not queried by active `lib/` runtime services (listings are stored flat in `public.resale_listings`, payments are settled directly between buyer and seller outside the app, and notifications run off `public.transfer_chats`).
4. **Separate Booking Proof Document Upload (`[TBD]`):**
   - ResaleHub operates strictly as a non-custodial P2P connection platform (`"(Settle directly with seller)"`, `"Direct P2P Member"`, `"Direct Handover & Safety Guide"`). No in-app payment gateway or separate booking-proof PDF upload field is implemented in `lib/`.
5. **Mobile App Store Release Engineering (`android/` & `ios/`):**
   - **Android Release Signing:** `android/app/build.gradle` currently uses `signingConfig = signingConfigs.debug` for `release` builds; generating a production upload keystore (`.jks` + `android/key.properties`) and building a signed `.aab` (`flutter build appbundle --release`) is `[TBD]`.
   - **Android Gradle Wrapper Version:** `android/gradle/wrapper/gradle-wrapper.properties` is on Gradle `9.1.0` while Flutter `3.50.2` expects `9.3.1` (currently bypassed via `--android-skip-build-dependency-validation`) `[TBD]`.
   - **iOS Cloud Build Pipeline:** Because development runs on Windows, a macOS CI workflow (Codemagic or GitHub Actions `macos-latest`) to sign and upload `.ipa` builds to TestFlight / App Store Connect is `[TBD]`.
6. **Production Operations (`[TBD]`):**
   - **Custom SMTP (Resend / Brevo):** Supabase's default mailer is rate-limited (`2 emails/hour`), so `Confirm email` is currently kept `OFF` in Supabase Dashboard until Custom SMTP is connected.
   - **Background OS Push Notifications (FCM / APNs):** Current notifications (`ChatNotificationProvider` + `InAppNotificationService`) work in-app while the app is open/foregrounded; Firebase Cloud Messaging / APNs background push when the mobile app is terminated is `[TBD]`.
   - **Sentry DSN & Web Analytics:** `SENTRY_DSN` activation in `.env` and optional GA4 / Cloudflare Web Analytics snippet in `web/index.html` are `[TBD]`.
