# ResaleHub - Comprehensive Test Cases & Regression Testing Document

**Project Name:** ResaleHub (Booking Resale Marketplace)  
**Document Version:** 1.0.0  
**Target Platforms:** Flutter Web (Desktop/Tablet/Mobile Web), Android (APK/AAB), iOS  
**Backend:** Supabase (PostgreSQL, Auth, Storage, Realtime) & Sentry Monitoring  
**Classification:** Quality Assurance & Release Validation Master Suite  

---

## 1. Test Strategy & Scope

This document defines the end-to-end testing specifications for **ResaleHub**, covering:
- **Smoke & Sanity Testing:** High-level validation of critical user journeys.
- **Functional & Business Logic Testing:** Deep functional coverage for Buyers, Sellers, and Service Providers/Hosts.
- **Regression Testing Suite:** Mandatory test cases executed prior to every production deployment.
- **Security & Data Isolation Testing:** Validation of Supabase Row-Level Security (RLS) policies and private chat thread scopes.
- **Cross-Platform & Responsive Testing:** Verification across mobile viewports, tablet break-points, and widescreen desktop layouts.
- **Non-Functional Testing:** Network interruption, error resilience, image upload constraints, and Sentry crash reporting.

---

## 2. Priority & Severity Classification

| Priority | Level | Definition | SLA / Release Gate |
|---|---|---|---|
| **P0** | Critical / Blocker | Core flow failure (Auth, Listing Creation, Direct Host Contact, Chat, RLS breach). App cannot ship. | Zero tolerance. Must pass 100% in regression. |
| **P1** | High | Major feature disruption without fatal crash (Filter malfunctioning, discount calculation mismatch). | Must be resolved before release or documented with hotfix. |
| **P2** | Medium | Minor cosmetic, non-blocking UI glitches or slow fallback behaviors. | Can be scheduled for subsequent sprint if risk is low. |
| **P3** | Low | Minor text typos, subtle styling enhancements, edge-case micro-animations. | Backlog polish. |

---

## 3. Test Cases Matrix

### Module 1: Authentication & User Profiles

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-AUTH-001** | Auth | User Registration with Valid Data | User is on Auth Screen (Sign Up tab) | 1. Enter Full Name.<br>2. Enter Phone Number.<br>3. Enter valid Email.<br>4. Enter Password (>= 6 chars).<br>5. Tap "Create Free Account". | Account is created in Supabase Auth & public `profiles` table. User is redirected to Main Marketplace Feed. | **P0** |
| **TC-AUTH-002** | Auth | Registration with Existing Email | Email already registered | 1. Enter details with existing email.<br>2. Submit form. | Appropriate error banner appears ("Email already registered / User already exists"). App does not crash. | **P1** |
| **TC-AUTH-003** | Auth | Registration Client Validations | Auth Screen open | 1. Leave Name empty -> Submit.<br>2. Enter invalid email (e.g. `test@`) -> Submit.<br>3. Enter password < 6 chars -> Submit. | Validation messages display: "Please enter your full name", "Please enter a valid email address", "Password must be at least 6 characters". | **P1** |
| **TC-AUTH-004** | Auth | Login with Valid Credentials | User account exists | 1. Select "Log In" tab.<br>2. Enter correct email and password.<br>3. Tap "Log In to Account". | Auth state updates, JWT saved in secure storage, user lands on Marketplace Feed with personalized header. | **P0** |
| **TC-AUTH-005** | Auth | Login with Incorrect Password | User account exists | 1. Enter registered email.<br>2. Enter wrong password.<br>3. Submit. | Error message shown: "Invalid login credentials". Form remains editable. | **P0** |
| **TC-AUTH-006** | Auth | Magic Login Link Request | Registered email address | 1. Click "Email Me a Magic Login Link".<br>2. Enter email in modal.<br>3. Tap "Send Magic Link". | Confirmation toast shows "✓ Magic login link sent to your email". OTP/Link sent via Supabase. | **P1** |
| **TC-AUTH-007** | Auth | Forgot Password Reset Email | Registered email address | 1. Click "Forgot Password?".<br>2. Enter email.<br>3. Tap "Send Reset Link". | Password reset email sent. User receives link to reset password securely. | **P1** |
| **TC-AUTH-008** | Auth | AuthGate Session Persistence | User is logged in | 1. Reload Web Page or Restart App.<br>2. Check initial route. | `AuthGate` detects active session; loads `MainNavigationShell` directly without kicking user back to Login. | **P0** |
| **TC-AUTH-009** | Auth | User Logout | User logged in | 1. On Mobile: Tap red "Logout" badge in App Bar.<br>2. On Desktop/Profile: Tap "Sign Out". | Session cleared from memory and storage, user routed back to `AuthScreen`. | **P0** |
| **TC-AUTH-010** | Profile | Profile Picture Upload & Update | User on My Account tab | 1. Tap Camera / Gallery icon on avatar.<br>2. Select PNG/JPG image.<br>3. Confirm upload. | Image uploaded to Supabase `avatars` bucket. Profile record updated with new URL; avatar refreshes immediately across app. | **P1** |

---

### Module 2: Marketplace Feed, Discovery & Navigation

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-FEED-001** | Feed | Responsive Navigation Layout | Logged in user | 1. View on Desktop (> 768px).<br>2. Resize viewport to Mobile (< 768px). | Desktop renders top bar with logo, tabs, and action buttons. Mobile renders clean top bar + bottom navigation bar. | **P0** |
| **TC-FEED-002** | Feed | Hero Banner Display & Copy | On Feed Screen | 1. Observe Hero Banner content and stat pills. | Banner displays "Explore Booking Resales with Big Discounts" and 3 pills: "🏨 Call Property Directly", "💬 Chat Directly", "🎉 Big Savings". | **P2** |
| **TC-FEED-003** | Feed | How It Works 3-Step Banner | On Feed Screen | 1. Check the 3-step connection banner below categories. | Step 1: "Seller Lists", Step 2: "Buyer Chats", Step 3: "Booking Confirmed" with clean icons and badge numbers 1, 2, 3. | **P1** |
| **TC-FEED-004** | Feed | Category Filter Selection | Ads exist in multiple categories | 1. Tap "Hotels" category pill.<br>2. Tap "Venues".<br>3. Tap "All". | Grid instantly filters to show only listings matching the selected category; "All" restores all listings. | **P0** |
| **TC-FEED-005** | Feed | Live Keyword Search Filtering | Feed loaded with ads | 1. Type partial title (e.g. "Taj") in search bar.<br>2. Type location name (e.g. "Goa").<br>3. Clear search using clear button. | Grid filters in real-time matching title, location, or host name. Clear button restores entire listing set. | **P0** |
| **TC-FEED-006** | Feed | Location Picker - Popular Indian Cities | On Feed Screen | 1. Click Location Pill in search row.<br>2. Select "Hyderabad, Telangana". | Location pill updates to "Hyderabad". Feed filters to ads located in Hyderabad. Counter reflects local deal count. | **P0** |
| **TC-FEED-007** | Feed | Location Picker - "All India" Mode | Specific city selected | 1. Click Location Pill.<br>2. Select "All India". | Location pill displays "All India". All verified ads across India load without location restrictions. | **P0** |
| **TC-FEED-008** | Feed | Location Auto-Detection via IP | GPS/IP service enabled | 1. Open Location modal.<br>2. Tap "Use Current Location". | Service queries IP Geolocation, detects city/state, sets location, and persists preference in `SharedPreferences`. | **P1** |
| **TC-FEED-009** | Feed | Empty State Display & Fallback CTA | Filter query with 0 results | 1. Search for non-existent keyword `xyz999`. | Clean empty state appears: "No resale bookings found...". "Browse All India Deals" button resets filters when clicked. | **P1** |
| **TC-FEED-010** | Feed | Responsive Listing Cards Grid | Feed with ads | 1. Inspect grid on Mobile (<= 600px).<br>2. Inspect on Tablet (768px).<br>3. Inspect on Desktop (1100px+). | Mobile: 2-column side-by-side grid.<br>Tablet: 3 columns.<br>Desktop: 4 columns. Cards show price, discount badge, verified tag, date. | **P1** |
| **TC-FEED-011** | Feed | Footer Navigation & City Links | Bottom of Feed screen | 1. Scroll to Marketplace Footer.<br>2. Click any city link (e.g. "Mumbai Deals"). | Feed jumps to top, updates location filter to selected city, and filters listings accordingly. | **P2** |

---

### Module 3: Listing Creation & Management (Seller Flow)

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-LIST-001** | Create Ad | Open Create Listing Form | Logged in user | 1. Tap "+ Post Free Ad" button in header/nav. | Create Listing screen opens with empty form and clean pre-selected category ("Hotels"). | **P0** |
| **TC-LIST-002** | Create Ad | Form Validation - Required Fields | Create Listing open | 1. Leave form empty and tap "Publish Listing". | Validation errors highlight: "Title is required", "Property / Service name is required", "Host phone number is required", "Prices required". Form does not submit. | **P0** |
| **TC-LIST-003** | Create Ad | Host Phone Validation | Create Listing open | 1. Enter "123" in Host Phone.<br>2. Enter "abcdefghij".<br>3. Enter valid "+91 98765 43210". | Invalid entries trigger: "Enter a valid phone number (7–15 digits)". Valid input clears error. | **P0** |
| **TC-LIST-004** | Create Ad | Auto-Calculated Discount Percentage | Create Listing open | 1. Enter Original Price: `1000`.<br>2. Enter Resale Price: `700`. | Green savings badge auto-calculates and displays `30% OFF` with `$300 Buyer Savings`. | **P1** |
| **TC-LIST-005** | Create Ad | Price Validation - Resale >= Original | Create Listing open | 1. Enter Original Price: `500`.<br>2. Enter Resale Price: `600`. | Validator blocks submission: "Must be less than original ($500)". | **P0** |
| **TC-LIST-006** | Create Ad | Event Date Selection | Create Listing open | 1. Tap Event Date picker.<br>2. Pick date within next 30 days. | Selected date formats cleanly (e.g., "Sat, Oct 15, 2026"). Past dates prevented if configured. | **P1** |
| **TC-LIST-007** | Create Ad | Photo Upload via File Picker / Camera | Create Listing open | 1. Tap upload container.<br>2. Select image file (JPG/PNG). | Image displays in preview with "Change" and "Remove" action buttons. Image bytes ready for upload. | **P1** |
| **TC-LIST-008** | Create Ad | Successful Ad Publishing | Valid form inputs filled | 1. Fill all required fields.<br>2. Tap "Publish Resale Ad". | Image uploads to Supabase storage bucket `listing-images`. Row inserts into `resale_listings` with status `active`. User redirected to feed; ad appears at top of feed. | **P0** |
| **TC-LIST-009** | My Ads | View My Listed Ads Screen | Seller has active ads | 1. Navigate to "My Ads" tab. | Header stats display Seller Name and count of active listings. All seller-owned ads render with action sheet trigger. | **P0** |
| **TC-LIST-010** | Edit Ad | Edit Existing Listing | Seller owns listing | 1. On My Ads, tap ⋮ -> "Edit Ad".<br>2. Modify price from $700 to $650.<br>3. Tap "Save Changes". | Supabase row updates. Local state reflects updated price and recalculates discount percentage immediately. | **P0** |
| **TC-LIST-011** | Delete Ad | Delete Ad with Confirmation Modal | Seller owns listing | 1. Tap "Delete Ad".<br>2. Modal warns about permanent removal.<br>3. Confirm "Yes, Delete Listing". | Row removed from Supabase and in-memory list. Image removed from storage bucket. SnackBar confirms deletion. | **P0** |
| **TC-LIST-012** | Security | Non-Owner Delete/Edit Prevention | User B logged in | 1. Attempt to call update/delete on User A's listing ID. | Supabase RLS rule (`auth.uid() = seller_id`) rejects modification with error. Data integrity protected. | **P0** |

---

### Module 4: Booking Details & 3-Party Direct Reachout

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-DET-001** | Details | Listing Detail Navigation | User on Feed screen | 1. Click on any listing card. | `BookingDetailScreen` opens with hero photo, category badge, event date, location, verified host badge, and full price breakdown. | **P0** |
| **TC-DET-002** | Details | Price Breakdown Calculation | Detail screen open | 1. Check Original, Resale, Deposit Paid, and Savings values. | Math matches exactly: `Original Price - Resale Price = Buyer Savings`. Deposit lost matches deposit paid. | **P1** |
| **TC-DET-003** | Details | Host Direct Contact Modal & Masked Phone | Buyer viewing detail | 1. Tap "Contact Service Provider / Host". | Modal opens showing property name, booking date, and masked phone (`+91 ••••• •••••`) with verification checklist. | **P0** |
| **TC-DET-004** | Details | Reveal Host Phone Number | Host Contact dialog open | 1. Tap "Show Full Phone Number". | Number reveals unmasked (e.g. `+91 98765 43210`). Action buttons "WhatsApp" and "Call Host" appear. | **P0** |
| **TC-DET-005** | Details | Direct WhatsApp Launcher | Number revealed | 1. Tap "WhatsApp" button. | Pre-filled URL `https://wa.me/<phone>?text=<inquiry message>` triggers external WhatsApp application with booking context. Phone copied to clipboard. | **P0** |
| **TC-DET-006** | Details | Direct Phone Call Dialer | Number revealed | 1. Tap "Call Host" button. | System dialer launches with `tel:<phone>` on mobile devices. SnackBar confirms phone number copied. | **P0** |
| **TC-DET-007** | Details | Google Maps Location Launcher | Ad has valid map URL | 1. Tap "Google Maps" button in contact dialog. | Google Maps or web browser opens with property coordinates/link for route verification. | **P1** |
| **TC-DET-008** | Details | Share Deal Modal | On Listing Detail | 1. Tap "Share This Deal with Friends". | Share modal opens with direct web link (`/ad?id=<id>`), "Copy Link" button, and WhatsApp / Facebook / Twitter quick share buttons. | **P1** |
| **TC-DET-009** | Details | Seller Viewing Own Listing Safeguard | Seller viewing own ad | 1. Tap "Chat with Seller". | System prevents self-chat: SnackBar notifies "This is your own listing." | **P1** |

---

### Module 5: Tri-Party Status Stepper & Transfer Lifecycle

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-LIFE-001** | Stepper | 4-Stage Transfer Stepper Rendering | On Booking Detail screen | 1. Inspect `TriPartyStatusStepper` widget. | Stepper displays: `1. Ad Listed` -> `2. Buyer Connected` -> `3. Host Verified` -> `4. Handover Done` with active progress indicators. | **P1** |
| **TC-LIFE-002** | Lifecycle | Buyer Connects / Initiates Chat | Buyer on Ad Detail | 1. Tap "Chat with Seller". | Route opens `ChatDetailScreen` with thread ID `{listingId}_{buyerId}`. Status transitions to `Buyer Connected`. | **P0** |
| **TC-LIFE-003** | Lifecycle | Host Verification Checkoff | Chat thread active | 1. Buyer & Seller verify booking with Host via call/WhatsApp.<br>2. Step 3 "Host Verified" confirmed. | Transfer stepper advances to Step 3. Both parties see verification status. | **P1** |
| **TC-LIFE-004** | Lifecycle | Mark as Sold / Deal Finalization | Seller in chat thread | 1. Seller taps "Mark as Sold" after handover confirmation. | Ad status in Supabase updates to `sold`, `current_buyer_id` and `current_buyer_name` recorded. Stepper completes to Step 4. | **P0** |
| **TC-LIFE-005** | Lifecycle | Sold Ad Feed Invisibility | Ad marked as sold | 1. Navigate back to Marketplace Feed. | Sold listing is no longer shown in active recommendations grid (`status != 'listed'`). | **P0** |

---

### Module 6: Real-Time Chat & Private Communication

| Test ID | Module | Test Description | Preconditions | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-CHAT-001** | Chat | Private Thread ID Scoping | Buyer A and Buyer B on same Ad | 1. Buyer A opens chat.<br>2. Buyer B opens chat.<br>3. Inspect generated thread IDs. | Buyer A thread is `{listingId}_{buyerA_id}`. Buyer B thread is `{listingId}_{buyerB_id}`. Conversations are completely isolated. | **P0** |
| **TC-CHAT-002** | Chat | Optimistic UI Message Sending | Chat screen open | 1. Type message "Is this still available?".<br>2. Tap Send button. | Message renders instantly in chat bubble (optimistic update). Message persists asynchronously to Supabase `transfer_chats`. | **P0** |
| **TC-CHAT-003** | Chat | Real-Time Message Receipt | Two browser windows (Buyer & Seller) | 1. Buyer sends message.<br>2. Observe Seller's chat window without refreshing. | Supabase Realtime channel triggers; Seller receives new message bubble within < 1 second. | **P0** |
| **TC-CHAT-004** | Chat | Unread Messages Badge Counter | App open on Feed/Nav | 1. Receive incoming message from another user in background. | Chat tab icon displays red unread badge counter reflecting unread message count. | **P1** |
| **TC-CHAT-005** | Chat | Message Action Menu | Message bubble in chat | 1. Long-press (mobile) or tap message options.<br>2. Tap "Copy Text".<br>3. Tap "Star Message". | Message text copied to clipboard. Star icon attaches to message. | **P2** |
| **TC-CHAT-006** | Chat | Empty Chat Input Prevention | In chat detail | 1. Tap send with empty or whitespace-only text. | No message sent. Input field remains unfocused without network request. | **P2** |
| **TC-CHAT-007** | Chat | Chats List Thread Overview | User has active chats | 1. Navigate to Chats tab. | List of recent conversations displays listing title, other user name, last message snippet, and relative timestamp. | **P0** |

---

### Module 7: Cross-Platform & Responsive Layout Testing

| Test ID | Module | Test Description | Target Platform | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-RESP-001** | Responsive | Desktop Widescreen Layout (>= 1200px) | Chrome / Edge Web | 1. View home page at 1440x900 resolution. | Max width constrained to 1200px centered. Top bar with logo and nav links. 4-column ad grid with sharp spacing. | **P1** |
| **TC-RESP-002** | Responsive | Tablet Viewport (768px - 1024px) | iPad / Tablet Browser | 1. View at 768px width. | Top desktop bar adjusts gracefully; 3-column listing grid; touch-friendly target sizes. | **P1** |
| **TC-RESP-003** | Responsive | Mobile Screen Viewport (360px - 480px) | Android / iOS / Mobile Web | 1. View at 390px (iPhone 14 / Pixel 7). | Top bar switches to compact mobile bar with logo. Bottom navigation bar active. 2-column side-by-side listing grid. | **P0** |
| **TC-RESP-004** | Responsive | Brand Icon Rounded Corners | All Platforms | 1. Inspect app icon on Web top-left corner, favicon, Android launcher, and mobile app bar. | Icon has smooth rounded corners with NO dark black square borders on any platform. | **P0** |
| **TC-RESP-005** | Platform | Direct URL Deep Linking (`/ad?id=...`) | Web Browser | 1. Open URL `http://localhost:8080/#/ad?id=<valid_id>` directly. | `AdPageResolver` resolves listing from Supabase by ID and renders detail screen directly without broken state. | **P0** |
| **TC-RESP-006** | Platform | Browser Refresh Resistance | Web Browser | 1. Navigate to Chat or Detail screen.<br>2. Press browser Refresh (F5 / Ctrl+R). | App re-initializes gracefully via `AuthGate` and route resolver without 404 or white screen. | **P0** |

---

### Module 8: Security, RLS & Non-Functional Testing

| Test ID | Module | Test Description | Test Steps | Expected Result | Priority |
|---|---|---|---|---|---|---|
| **TC-SEC-001** | Security | Supabase RLS - Private Chat Query Isolation | 1. Query Supabase `transfer_chats` table using User C's token for thread `ad123_buyerA`. | Query returns empty set. Row-Level Security blocks unauthorized read access. | **P0** |
| **TC-SEC-002** | Security | Supabase RLS - Listing Modification Lockdown | 1. Execute SQL update/delete on `resale_listings` where `seller_id != auth.uid()`. | Database rejects command with `PGRST301 / RLS policy violation`. | **P0** |
| **TC-PERF-001** | Performance | Feed Pagination Load Performance | 1. Scroll down feed past 20 items. | `loadMore` fetches next page chunk smoothly with progress indicator without freezing UI thread. | **P1** |
| **TC-PERF-002** | Performance | Image Compression on Upload | 1. Select high-res 12MB photo for ad. | `imagePicker` compresses to 80% quality and max 1200px width before network transfer. Fast upload completed. | **P1** |
| **TC-MON-001** | Monitoring | Sentry Crash & Error Capture | 1. Trigger simulated network timeout or uncaught error. | Sentry captures event payload, environment (`production`/`development`), stack trace, and device metadata. | **P1** |
| **TC-EDGE-001** | Edge Case | Offline / Network Disconnection Handling | 1. Disconnect Wi-Fi / enable Airplane mode.<br>2. Browse app / attempt action. | App gracefully shows retry message or cached listings. Does not throw red screen exception. | **P1** |

---

## 4. Master Regression Checklist (Pre-Deployment Gate)

Before triggering any production build or store submission, QA must execute and sign off on this condensed **P0 Blocker Checklist**:

- [ ] **1. Authentication Gate:** User can sign up, log in, persist session across refresh, and log out cleanly.
- [ ] **2. Discovery & Search:** Location picker filters ads accurately (Popular cities + All India). Search bar filters by keywords.
- [ ] **3. Ad Creation:** Seller can post an ad with valid host contact phone, auto-calculated discount, and photo upload.
- [ ] **4. Host Direct Reachout:** Buyer can click "Contact Service Provider / Host", reveal unmasked phone, and trigger WhatsApp / Phone dialer.
- [ ] **5. Private Chat:** Buyer can initiate chat with seller; messages stream in real time; thread is private to buyer & seller.
- [ ] **6. Status Stepper:** Lifecycle moves from Listed -> Connected -> Host Verified -> Handover Done.
- [ ] **7. Ad Management:** Seller can edit price and delete ad via confirmation dialog.
- [ ] **8. Visual & Branding Consistency:** App logo has clean rounded corners across Web navbar, mobile header, and launcher.

---

## 5. Bug Reporting Standard

When filing defects against this document, use the following template:

```markdown
### [BUG-ID] Brief descriptive summary

- **Test ID Reference:** e.g., TC-AUTH-004 / TC-DET-004
- **Severity / Priority:** Blocker (P0) / High (P1) / Medium (P2)
- **Environment:** Flutter Web (Chrome v128) / Android 14 APK
- **Preconditions:** User logged in as Buyer
- **Steps to Reproduce:**
  1. Navigate to ...
  2. Click on ...
  3. Observe ...
- **Expected Result:** What the specification requires.
- **Actual Result:** What actually occurred (include screenshot / error log).
- **Sentry Event ID:** (if applicable)
```
