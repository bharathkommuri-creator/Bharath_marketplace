# GEMINI.md — ResaleHub (`resale_marketplace`) Project Context

This file gives fresh agent sessions accurate context on the **ResaleHub** architecture, backend/auth configuration, deployment setup, conventions, and pending work.

---

## 1. Project Overview

- **Product:** **ResaleHub** — a cross-platform (Web, Android, iOS) marketplace for reselling non-refundable service bookings (`Hotels`, `Venues`, `Photography`, `Catering`, `Gyms`, `Events`, `Others`).
- **Core Domain Model (3-Party Transfer):**
  1. **Original Buyer (Seller):** Lists an unusable booking, sets resale price/discount, and hands over booking details.
  2. **New Buyer:** Claims discounted bookings and chats directly in private threads.
  3. **Service Provider (Host/Vendor):** Verifies booking validity and approves guest/reservation reassignment.
- **Tech Stack:** Flutter (`3.50.2`, stable) + `provider` + `supabase_flutter` + `sentry_flutter` + `shared_preferences` + `image_picker` + `url_launcher`.
- **Live Website:** `https://resalehub.in` (Netlify site `resalehub-app` / `https://resalehub-app.netlify.app`; DNS via Namecheap).
- **Git Remote:** `origin` → `https://github.com/bharathkommuri-creator/Bharath_marketplace.git` (`main`).

---

## 2. App Architecture (`lib/`)

```text
lib/
├── main.dart                     # Env bootstrap, Supabase + Sentry init, deep routes, AuthGate
├── theme/app_theme.dart          # Material 3 Emerald White & Green theme (Inter font)
├── models/
│   ├── profile.dart              # Profile, UserRole (serviceProvider, seller, buyer)
│   ├── booking.dart              # Booking metadata, price/deposit, location, proof
│   ├── resale_listing.dart       # ResaleListing, ListingStatus, TransferStep
│   └── transfer_chat.dart        # TransferChatMessage
├── providers/                    # State management via package:provider (ChangeNotifier)
│   ├── auth_provider.dart        # Supabase auth, session restore, profile auto-heal, avatar upload
│   ├── marketplace_provider.dart # Paginated feed (_pageSize=20), filters, location prefs, listing CRUD
│   ├── transfer_provider.dart    # Thread message cache, optimistic sends, transfer step updates
│   └── chat_notification_provider.dart # Unread counts, Realtime + 15s polling, toggle persistence
├── services/
│   ├── chat_service.dart         # transfer_chats queries/inserts scoped by thread_id
│   ├── in_app_notification_service.dart # Global navigatorKey overlay banner + haptics/sound
│   ├── storage_service.dart      # Supabase Storage uploads (listing-images, avatar-images)
│   ├── location_service.dart     # HTTPS IP geolocation (ipwho.is + ipapi.co fallback) & city list
│   └── mock_data_service.dart    # Fallback/sample models used in tests & demos
└── views/
    ├── auth/auth_screen.dart     # Login, Sign Up, Magic Link, Forgot Password UI
    ├── auth/auth_guard.dart      # requireLogin() helper, AuthGuard (deep links), GuestLoginPrompt (account tabs)
    ├── navigation/               # main_navigation_shell.dart & page_route_resolvers.dart
    ├── feed/                     # marketplace_feed_screen.dart + banner, cards, filters, footer
    ├── detail/                   # booking_detail_screen.dart + 3-party chat & status stepper
    ├── chats/                    # chats_list_screen.dart & chat_detail_screen.dart
    ├── my_ads/                   # Seller ads management + delete dialog
    ├── seller/                   # create_listing_screen.dart & edit_listing_screen.dart
    ├── profile/                  # profile_account_screen.dart (avatar, notification toggle) & public_profile_screen.dart
    └── common/share_ad_modal.dart # Web/mobile share modal (uses https://resalehub.in on mobile)
```

### Routing & Entry Flow
- [`lib/main.dart`](lib/main.dart) registers `MultiProvider` (`AuthProvider`, `MarketplaceProvider`, `TransferProvider`, `ChatNotificationProvider`) and sets `InAppNotificationService.navigatorKey`.
- `AuthGate` is the app home and is **open to guests**: everyone lands on the marketplace feed and can browse ads. It initializes `ChatNotificationProvider` only for logged-in users and calls `reset()` on logout.
- **Guest mode (OLX/Quikr style):** top-right **Log In** button (desktop navbar + mobile feed app bar) opens `AuthScreen(popOnLogin: true)` via `requireLogin(context)` (`lib/views/auth/auth_guard.dart`); the login page closes itself on success. Guests see ad cards, photo, price, location and description, but **not** the seller name/profile, host/provider name, host phone, map link or chat (`ListingCard` and `BookingDetailScreen` check `AuthProvider.isLoggedIn`). Chats / My Ads / Account tabs show `GuestLoginPrompt`; Post Ad calls `requireLogin` first.
- Named/URL routes handled in `onGenerateRoute`: `/ad?id=...` (`AdPageResolver`, public), `/chat?id=...` (`ChatPageResolver`, wrapped in `AuthGuard`), `/create-ad` (`CreateListingScreen`, wrapped in `AuthGuard`), fallback `AuthGate`.

### Chat & Notifications Architecture
- Private conversations are scoped by `threadId = "{listingId}_{buyerId}"` in `transfer_chats`.
- `TransferProvider` performs optimistic UI insertion first, then persists via `ChatService.insertMessage`.
- `ChatNotificationProvider` listens to Supabase Realtime and runs a 15-second polling fallback; unread timestamps and `notifications_enabled` persist in `SharedPreferences`. Notifications trigger `InAppNotificationService` when the target thread is not currently open.

---

## 3. Backend, Auth & Deployment Setup

### Supabase (`upcaqahypupwxjgpzwks.supabase.co`)
- **Secrets:** Stored in local gitignored `.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, optional `SENTRY_DSN`). Never commit `.env` or secret keys.
- **Database Schema & Migrations (`supabase/migrations/` + root `*.sql`):**
  - Core tables: `profiles`, `bookings`, `resale_listings`, `transfer_chats`, `transactions`.
  - Migration history also adds `thread_id`, `buyer_id`, `ad_id`, `sender_name` on `transfer_chats`, Realtime on `transfer_chats`, `avatar_url` on `profiles`, and `map_url` / phone / description fields on listings.
- **Storage Buckets:** Public buckets `listing-images` and `avatar-images` (5 MB limit, `jpg`/`jpeg`/`png`/`webp`, stored as `{userId}/...`).
- **Auth Configuration (Important):**
  - `Enable email provider` and `Allow new users to sign up` are **ON**; **`Confirm email` is currently OFF** because Supabase's built-in mailer is capped at **2 emails/hour** (`email rate limit exceeded`). Keep it OFF until Custom SMTP (Resend/Brevo/etc.) is configured.
  - **Auth URL Configuration:** `Site URL` = `https://resalehub.in`. Keep `https://resalehub.in/**`, `https://www.resalehub.in/**`, `http://localhost:8080/**`, and `http://localhost:*/**` in **Redirect URLs** so both production and local development (`Uri.base.origin` in `auth_provider.dart`) work.
  - **Shared DB Warning:** Local `.env` currently points to the same live Supabase project as `https://resalehub.in`. Avoid destructive writes during local testing, or introduce `.env.dev` once real user traffic grows.
  - **Guest data exposure (known limitation):** Guest hiding of seller/host/phone is **UI-level only**. `resale_listings` / `bookings` / `profiles` SELECT policies are `USING (true)` and the anon key ships in the web bundle, so anyone can still read `provider_phone`, `map_url`, seller IDs via the Supabase REST API. For real protection, move contact fields behind an authenticated-only view/RPC or column-level policy (backlog item 9).

### Web Hosting, DNS & Local Preview
- **Hosting:** Netlify project `resalehub-app` (`netlify.toml` publishes `build/web` with SPA rewrite `/* -> /index.html 200` and security headers; `web/_redirects` mirrors the SPA rule).
- **DNS (Namecheap BasicDNS for `resalehub.in`):**
  - `A Record`: `@` → `75.2.60.5`
  - `CNAME Record`: `www` → `resalehub-app.netlify.app`
- **Critical Web Build Requirement:** Always build web releases with:
  ```powershell
  flutter build web --release --dart-define-from-file=.env
  ```
  Netlify Drop ignores dotfiles (`.env`), which previously caused a blank-screen startup crash when `/assets/.env` fell back to `index.html`. `lib/main.dart` now reads `String.fromEnvironment(...)` first and falls back to `dotenv.load(fileName: '.env')` only when compile-time defines are absent (e.g., local `flutter run`).
- **Local Web Preview:** Run `py serve.py` after building to serve `build/web` on `http://localhost:8080` (includes `.wasm` MIME type, COOP/COEP headers, `HEAD` support, and SPA fallback).

---

## 4. Coding & Workflow Conventions

- **Linter:** Follows `package:flutter_lints/flutter.yaml` via `analysis_options.yaml`. Run `flutter analyze` and `flutter test` before committing or releasing.
- **Cross-Platform I/O:** Use `Uint8List` byte APIs (`StorageService.uploadListingImageBytes`, `uploadAvatarBytes`) instead of `dart:io` `File` so Web, Android, and iOS share identical upload code.
- **Theme:** Centralize colors and component styles in `AppTheme` (`lib/theme/app_theme.dart`).
- **Share URLs:** `lib/views/common/share_ad_modal.dart` uses `Uri.base.origin` on web and `https://resalehub.in/ad?id=<id>` on mobile.
- **Git Hygiene:** Keep `.env`, `.env.*`, `build/`, `.netlify/`, `*.jks`, `*.keystore`, and `android/key.properties` ignored in `.gitignore`.

---

## 5. Pending Tasks & Store Readiness Backlog

### High Priority — Google Play Store & Apple App Store Blockers
1. **Replace `com.example.*` Identifiers:**
   - Change `com.example.resale_marketplace` in `android/app/build.gradle` (`namespace`, `applicationId`) and `android/app/src/main/kotlin/.../MainActivity.kt`, and `com.example.resaleMarketplace` in `ios/Runner.xcodeproj/project.pbxproj` to a real reverse-domain ID (recommended: `in.resalehub.app`).
   - Update Android `android:label` (`android/app/src/main/AndroidManifest.xml`) and iOS `CFBundleName` / `CFBundleDisplayName` (`ios/Runner/Info.plist`) to `ResaleHub`.
2. **Android Release Signing & `.aab` Build:**
   - Generate an upload keystore (`.jks`), configure gitignored `android/key.properties`, replace `signingConfig = signingConfigs.debug` in `android/app/build.gradle`, and build via `flutter build appbundle --release`.
3. **iOS `Info.plist` Usage Descriptions:**
   - Add `NSPhotoLibraryUsageDescription` and `NSCameraUsageDescription` to `ios/Runner/Info.plist` (required because `image_picker` is used for avatar uploads in `lib/views/profile/profile_account_screen.dart`).
4. **Store Compliance (Mandatory):**
   - Implement an in-app **Delete Account** flow in `profile_account_screen.dart` backed by a Supabase Edge Function/RPC to delete `auth.users` + user data (required by Apple App Store Guideline 5.1.1(v) and Google Play Data Safety).
   - Host a public Privacy Policy page (e.g., `web/privacy.html` → `https://resalehub.in/privacy.html`).
5. **iOS Cloud Build Pipeline:**
   - Because development is on Windows, configure Codemagic or a GitHub Actions `macos-latest` workflow to build and upload signed `.ipa` packages to App Store Connect.

### Medium Priority — Auth & Scaling Improvements
6. **Auth UX Fixes (`auth_provider.dart` / `auth_screen.dart`):**
   - Pass `emailRedirectTo: kIsWeb ? Uri.base.origin : null` in `AuthProvider.signUp()`.
   - Add a "Resend Confirmation Email" action, handle `over_email_send_rate_limit` errors cleanly, and align the Sign Up phone input / Login `"Mobile Number or Email Address"` label with actual email-based auth.
7. **Custom SMTP & Environment Split:**
   - Configure Custom SMTP (Resend/Brevo) in Supabase before re-enabling `Confirm email` or promoting Password Reset / Magic Links in production.
   - Separate dev vs prod Supabase projects (`.env` vs `.env.prod`) once live users onboard.
8. **Docs Sync:** Keep `PROJECT_DOCUMENTATION.md` and `TEST_CASES_DOCUMENT.md` updated as store/auth changes land (add TC-GUEST-001..003 from `test/widget_test.dart`).
9. **Server-side guest protection:** Hide `provider_phone`, `map_url`, seller identity from anon users at the database level (authenticated-only view/RPC or column privileges) so guest restrictions can't be bypassed through the REST API.
