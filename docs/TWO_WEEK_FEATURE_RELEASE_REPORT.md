# ResaleHub — Two-Week Product & Feature Release Report

**Reporting Period:** December 3, 2026 – December 16, 2026  
**Product:** ResaleHub (`https://resalehub.in`) — Booking Transfer Marketplace  
**Platforms Covered:** Web (Desktop & Mobile Browser), Android App, and iOS App  
**Prepared For:** Founders, Stakeholders, Product, QA & Operations Teams

---

## 1. Executive Summary

Over the last two weeks, **ResaleHub** evolved from an early functional prototype into a **store-compliant, trust-focused, India-ready Booking Transfer Marketplace**.

More than **32 user-facing features, trust & safety protections, and operational tools** were shipped across Web, Android, and iOS. Every enhancement focused on five core business outcomes:

1. **Higher Buyer Conversion:** Open guest browsing (no forced login wall), Indian Rupee (`₹`) pricing, smart urgency/deal badges, rich filtering & sorting, and anonymized *"Recently Transferred on ResaleHub"* social proof.
2. **Smoother Seller Experience:** Multi-photo uploads (up to 5 photos) with automatic compression & watermarking, live deposit-recovery calculators, character counters, map link previews, listing view/chat stats, and a 1-click *"Mark as Transferred"* workflow.
3. **Stronger Trust, Privacy & App Store Compliance:** Server-level contact masking for guests and closed deals, in-app *Report Listing* & *Block User* protections, permanent *Delete Account* self-service, honest non-custodial P2P disclosures, and Public Privacy Policy & Terms pages.
4. **Modern Account & Login Experience:** *"Continue with Google"* (Web, Android, iOS), *"Continue with Apple"* (iOS/macOS), password visibility toggle, password recovery, compressed profile photos, and inline profile editing.
5. **Founder Operations & Reliability:** A role-gated **Founder Moderation Panel (`/admin`)**, automatic midnight IST expiry of past-date bookings, automated nightly database backups, and an expanded automated test suite (**62 passing tests**) plus a complete beginner Manual QA Kit.

---

## 2. Quick Snapshot — All Features Delivered (At a Glance)

| Area | Key Features Delivered | Who Benefits |
| :--- | :--- | :--- |
| **1. Guest Browsing & Navigation** | Open homepage without login wall, guest contact masking, multi-step browser Back/Forward history, desktop breadcrumbs, non-blocking offline retry banner | Guests & All Users |
| **2. Marketplace Discovery & Search** | Grid/Compact List toggle, Event Date & Max Budget filter modal, Category deal-count pills, 6-way Sort dropdown, shimmer skeleton loaders, urgency & *"Top Deal"* badges, *"Recently Transferred"* social-proof strip | Buyers |
| **3. Listing Details & Verification** | Full-screen photo lightbox carousel, visual price & savings bar, calendar countdown tile, expandable *"Read More"* descriptions, desktop text selection/copying, masked host phone reveal | Buyers |
| **4. Seller Posting & Ad Management** | Up to 5 photos per ad with auto-compression & subtle watermark, cover selection & `<` `>` reordering, privacy redaction tip, live deposit-recovery indicator, color-coded character counters, Google Maps preview tester | Sellers |
| **5. Seller Traction, Expiry & Closing** | Automatic IST midnight expiry from public feed, live **Views & Chats** counter on each ad, *"Update Date"* re-list flow, *"Mark as Transferred"* modal, structured exit-reason analytics | Sellers & Founders |
| **6. Buyer–Seller Chat Experience** | 1-tap chat icebreaker chips, pinned listing mini-card, pinned top safety tip, past-date booking notice pill, *"Starred Messages"* filter, polished empty states | Buyers & Sellers |
| **7. Login, Social Auth & Profile** | *"Continue with Google"*, *"Continue with Apple"* (iOS), password Show/Hide toggle, password reset & confirmation resend, auto-shrunk profile avatars (~25 KB), inline *Edit Profile*, space-efficient Account screen, interactive *Help & FAQs* search | All Members |
| **8. Trust, Safety & Moderation** | In-app *Report Listing*, full *Block User* & *Blocked Users* manager, role-gated **Founder Moderation Panel (`/admin`)**, non-custodial P2P copy & Indian Rupee (`₹`) standardization | All Users & Founders |
| **9. Legal, Store Readiness & Ops** | In-app *Delete Account*, hosted Privacy Policy & Terms pages, production `in.resalehub.app` Android/iOS IDs, reliable Web `.env` build configuration, nightly automated DB backups, 62 automated tests + Manual QA Testing Kit | Operations & App Stores |

---

## 3. Detailed Feature Breakdown (Plain-English Guide)

### Pillar 1 — Open Guest Browsing & Seamless Navigation

1. **Open Homepage Without a Forced Login Wall (OLX / Quikr Style)**
   - **What changed:** Visitors opening `resalehub.in` or the mobile app now land directly on the live marketplace feed instead of being blocked by a mandatory login screen.
   - **How privacy is protected:** Guests can browse photos, prices, discounts, dates, cities, and descriptions freely. However, sensitive details—**seller identity, host/venue name, host phone number, Google Maps link, and chat**—are protected both on screen and in the database until the visitor signs in.
   - **Clean guest navigation:** Guests see a simple **Log In** button in the top-right corner (and a dedicated **Log In** tab on mobile) that switches to **Account** once signed in, returning them directly to the listing or action they tapped.

2. **Natural Browser Back & Forward Button Behavior**
   - **What changed:** Clicking the web browser's **Back** button after opening a listing, switching tabs, or choosing a category (such as *Hotels* or *Venues*) now steps backward cleanly inside ResaleHub instead of accidentally exiting the website.

3. **Desktop Breadcrumb Trail & Non-Blocking Connection Banner**
   - **Desktop Breadcrumbs:** Wide screens display a clickable trail (`Explore > Category > Location > Listing Title`) at the top of every ad page for 1-click navigation back to a category or the main feed.
   - **Offline Retry Strip:** If a user's internet connection drops momentarily, a slim dark top strip appears (`"Connection issue — couldn't refresh latest data"`) with a 1-tap **Retry** button and dismiss option instead of blocking the screen.

---

### Pillar 2 — Marketplace Discovery, Filtering & Social Proof

4. **Grid View & Compact List View Toggle**
   - Buyers can switch between a visual **Card Grid** and a high-density horizontal **Compact List** view next to the `<N> Deals` counter. Their preferred view is remembered automatically on their device.

5. **Event Date & Max Budget Filter Modal**
   - A dedicated **Filters** button beside the search bar lets buyers narrow deals by:
     - **Event Date Window:** *Any Date*, *This Weekend*, *Next 7 Days*, *This Month*, or *Custom Dates* (calendar range picker).
     - **Maximum Budget (`₹`):** Quick chips (*Under ₹5,000*, *Under ₹15,000*, *Under ₹30,000*, *Under ₹50,000*) or any custom rupee amount.
   - Active filters appear as removable pills above the feed with a live updated deal count and a 1-tap clear button.

6. **Category Deal-Count Badges & 6-Way Category Sorting**
   - **Live Counts:** Category chips display how many matching active deals exist right now (e.g., `All (24)`, `Hotels (9)`, `Venues (4)`).
   - **Sort Dropdown:** Selecting any category reveals a **Sort By** menu supporting *Date Published*, *Relevance*, *Price: Low to High*, *Price: High to Low*, *Discount: High to Low*, and *Event Date: Soonest First*.

7. **Smart Card Signals & Shimmer Loading**
   - **Shimmer Skeletons:** Smooth animated placeholder cards match the exact responsive column layout while deals load.
   - **Countdown & Urgency Pills:** Every ad card shows a clear event countdown (*Today*, *Tomorrow*, *In 4 days*, etc.) alongside a subtle freshness indicator (*Just now*, *3h ago*, *New Today*).
   - **Auto *"Top Deal"* Ribbon:** Listings offering **30% or more off** automatically earn a highlighted **Top Deal** badge.

8. **Anonymized *"Recently Transferred on ResaleHub"* Social-Proof Strip**
   - When real deals are completed on ResaleHub, a compact horizontal strip highlights anonymized wins—showing only **Category + City**, **Rupees & Percentage Saved** (e.g., `Saved ₹14,000 (42% OFF)`), and relative time (`2d ago`), with zero personal or venue details exposed. When no transfers exist yet, the strip hides completely (never showing fake placeholder data).

---

### Pillar 3 — Listing Detail Page Upgrades

9. **Full-Screen Photo Carousel & Lightbox Viewer**
   - Buyers can swipe through up to 5 listing photos with dot indicators and a `1/5` counter, and tap any photo to open a full-screen zoomable pop-up viewer.

10. **Visual Price & Savings Breakdown Bar**
    - Upgrades the pricing summary with an intuitive two-tone proportional bar comparing **You Pay (`₹`)** vs. **You Save (`₹` and `% OFF`)** alongside the Original Booking Price and Seller Deposit.

11. **Calendar-Page Event Countdown Widget**
    - Displays the reservation date as a crisp calendar tile (`DEC • SAT / 26`) paired with the full date and a color-coded countdown pill (*Happening Today*, *Tomorrow*, *In X days*).

12. **Expandable Descriptions & Desktop Text Copy**
    - **Read More / Show Less:** Long descriptions collapse neatly to 3 lines on initial open so the **Chat with Seller** and **Contact Service Provider / Host** buttons stay visible higher on mobile screens.
    - **Easy Text Selection:** Desktop web users can highlight and copy listing descriptions, host details, chat messages, and help guides naturally like on OLX, without accidentally highlighting button labels.
    - **Streamlined Host Contact Popup:** Revealing the service provider's contact number gives clear **Copy Number**, **Google Maps**, and **Call Host** actions (removing clutter).

---

### Pillar 4 — Seller Ad Posting & Editing Power Tools

13. **Multi-Photo Upload (Up to 5 Photos) with Compression & Watermark**
    - Sellers can pick and upload up to **5 photos per listing** (accepting large raw smartphone photos up to 10 MB).
    - Every photo is automatically resized (max 1280px), stamped with a clean semi-transparent **"ResaleHub"** text watermark in the bottom-right corner, and compressed to ~80–150 KB so pages load fast and storage stays lean.
    - Sellers can tap **Set Cover** or use **`<` / `>` arrows** to reorder thumbnails anytime; deleting a photo or ad automatically cleans up unused files from cloud storage.
    - Includes a built-in **Privacy Tip** reminding sellers to blur or crop booking PINs, QR codes, and personal phone numbers before uploading screenshots.

14. **Live Deposit-Recovery Indicator**
    - As a seller types their *Original Price*, *Deposit Paid*, and *Resale Price*, a live feedback card immediately shows both buyer savings (`Buyers save ₹X (Y% OFF)`) and how much of their advance deposit they will recover (e.g., `You recover 85% of your ₹20,000 deposit`).

15. **Mandatory Description, Live Character Counters & Map Link Tester**
    - **Clear Field Rules:** Standardized mandatory **Description** (up to 3,000 chars), **Listing Title** (10–75 chars), and **Reason for Reselling** (10–200 chars) with inline validation and soft color-coded counters (slate → amber near limit → red if over limit, without silently cutting off existing text during edits).
    - **"Test" Google Maps Button:** Sellers pasting a Google Maps venue link can preview and verify it in 1 click before publishing.

---

### Pillar 5 — Seller Traction Stats, Auto-Expiry & Deal Closing

16. **Automatic Midnight IST Expiry of Past-Date Bookings**
    - Listings remain live in the public feed until **11:59:59 PM Indian Standard Time (IST)** on the day of the booking and automatically disappear from public search/browse right after midnight IST—regardless of the visitor's device timezone.
    - Past-date ads are **not** deleted: sellers still see them dimmed in **My Ads** with a **`● Date Passed`** badge and a 1-tap **`Update Date`** button in case the host allowed rescheduling, and existing buyer chats continue working without broken links.

17. **Listing Views & Chat Traction Counters**
    - Every card in **My Ads** displays a clean traction bar (`18 views • 4 chats`). Seller self-views and repeat opens in the same session are automatically excluded so numbers stay genuine.

18. **"Mark as Transferred" Flow & Persistent Exit Analytics**
    - Sellers can close a successful deal in 1 click using **Mark Transferred**, recording whether it was *Transferred on ResaleHub* or *Transferred outside ResaleHub* plus an optional note.
    - Transferred listings vanish immediately from the public feed, hide private host contact details from outside viewers, remain visible in **My Ads** with a green **`✓ Transferred`** badge (with editing locked), and keep existing chat history intact.
    - Both **Mark Transferred** and **Delete Ad** (*Host refunded / rescheduled*, *Decided to use it myself*, *Transferred elsewhere*, *Other*) record anonymized analytics (category, city, price, days to close) that survive even after an ad is deleted.

---

### Pillar 6 — Safer, Faster Buyer–Seller Chat

19. **1-Tap Chat Icebreaker Chips**
    - New empty chat threads present 4 helpful starter chips (*"Hi, is this booking still available?"*, *"Does the host charge a name-change fee?"*, *"Can we do a 3-way call with reception?"*, *"Is the asking price negotiable?"*) that pre-fill the message box for review before sending.

20. **Pinned Listing Mini-Card, Safety Banner & Past-Date Notice**
    - **Pinned Mini-Card:** Anchors the listing thumbnail, title, `₹` price, `% OFF`, and event date at the top of every conversation for 1-tap reference back to the ad.
    - **Pinned Safety Strip:** Reminds buyers at the top of chat: *"Safety tip: Always call the host to confirm name-transfer eligibility before paying."*
    - **Past-Date Notice Pill:** Clearly flags conversations whose booking date has already passed.

21. **Starred Messages Filter & Polished Empty States**
    - Users can long-press important chat messages to **Star / Unstar** them and toggle a **Starred Messages** filter in the chat header.
    - Empty states across *Feed*, *Chats*, and *My Ads* now use unified, animated cards with clear next-step buttons.

---

### Pillar 7 — Modern Authentication, Social Login & Profile Management

22. **"Continue with Google" & "Continue with Apple"**
    - Added **Continue with Google** across Web, Android, and iOS, plus native **Continue with Apple** on iOS/macOS (meeting Apple App Store Guideline 4.8 with equal-height 48px branding-compliant buttons, automatic first-login name capture, and deep-link return).

23. **Cleaner Email Login, Password Show/Hide & Account Recovery**
    - Simplified placeholders and labels on Login & Sign Up, added a **Show / Hide** toggle inside password fields, removed cluttering magic-link buttons, persisted mobile numbers on sign-up, and added **Forgot Password** reset + **Resend Confirmation Email** actions.

24. **Compressed Profile Avatars, Inline Edit Profile & Compact Account Layout**
    - **Auto-Shrunk Avatars:** Members can upload or remove a profile photo; photos are automatically center-cropped and compressed to ~25 KB in a dedicated secure storage bucket.
    - **Inline Edit Profile:** Members can update their Full Name and Mobile Number directly on **My Account** (automatically updating their seller name across active ads).
    - **Space-Efficient Header & Interactive Help / FAQs:** Redesigned the Account header to take far less vertical space and added a searchable, 7-topic expandable **Help & FAQs** modal alongside *Direct Handover & Safety Guide* and *Service Provider Verification* guides.

---

### Pillar 8 — Trust, UGC Safety, Indian Rupee (`₹`) & Founder Moderation

25. **100% Indian Rupee (`₹`) Standardization & Non-Custodial Accuracy**
    - Switched all prices, savings pills, share messages, and form inputs across the entire platform from USD (`$`) to Indian Rupees (`₹` with Indian comma formatting such as `₹15,000`).
    - Replaced legacy *"Escrow"* / *"ID Verified"* wording with accurate non-custodial peer-to-peer badges (*Booking Transfer Marketplace*, *Direct P2P Member*, *Verify with Host Directly*).

26. **In-App "Report Listing" & Full "Block User" Protection**
    - **Report Listing:** Logged-in members can report suspicious or inaccurate ads across 6 structured reasons (with duplicate-report protection and an optional 1-step *"Also block this seller"* checkbox).
    - **Block User:** Members can block abusive users from an ad page, chat menu, or public profile. Blocking immediately hides that user's ads and chats, prevents new messages at the database level, and can be reversed anytime under **My Account → Blocked Users**.

27. **Role-Gated Founder Moderation Panel (`/admin`)**
    - A protected console visible **only** to database-flagged admin accounts (non-admins and guests see *"Access Restricted"* and cannot call any admin functions).
    - **KPI Strip:** Displays live counts of *Open Reports*, *Resolved / Dismissed Reports*, *Active Listings*, and *Taken Down Listings*.
    - **Reports Queue Tab:** Filter by *Open / Resolved / Dismissed*, preview the reported ad, **Take Down Listing** (resolving all open reports on it at once with optional admin notes), or **Dismiss**.
    - **Listings & Verification Tab:** Search by title, city, or seller, filter taken-down ads, toggle **Verified** status in 1 click, and **Take Down** or **Restore** any listing without breaking chat history.

---

### Pillar 9 — Legal Pages, Store Readiness, Backups & Documentation

28. **In-App Account Deletion & Public Legal Pages**
    - Added a permanent **Delete Account** flow under **My Account** (required by Apple App Store Guideline 5.1.1(v) and Google Play Data Safety) that cleanly removes the user's account, listings, and uploaded images.
    - Published public **Privacy Policy** (`/privacy.html`) and **Terms of Use** (`/terms.html`) linked from the website footer and account dialogs.

29. **Production App Identifiers & Reliable Web Deployment**
    - Updated Android and iOS app identifiers from placeholder `com.example.*` IDs to `in.resalehub.app` with official **ResaleHub** app labels, iOS camera/photo permissions, and Sign in with Apple entitlements.
    - Hardened web startup configuration (`--dart-define-from-file=.env` with local fallback) so Netlify deployments never hit blank-screen startup errors.

30. **Automated Nightly Backups, 62 Automated Tests & Manual QA Kit**
    - Configured an automated nightly GitHub Actions database backup workflow.
    - Expanded automated unit and widget verification to **62 passing tests**.
    - Authored three comprehensive reference kits in the repository:
      - **Master Functional Specification** (`docs/MASTER_FUNCTIONAL_SPEC.md`)
      - **End-User Buyer & Seller Manual** (`docs/RESALEHUB_USER_MANUAL.md` & Word export)
      - **Beginner Manual QA Testing Kit** (`docs/qa_fresher/` — Test Plan, click-by-click CSV test cases, and Defect Log).

---

## 4. Day-by-Day Delivery Timeline (Dec 5 – Dec 16, 2026)

| Date | Milestone Summary |
| :--- | :--- |
| **Dec 5, 2026** | Web startup reliability fix (`--dart-define` environment bootstrap), share-link domain polish, and web manifest cleanup. |
| **Dec 8–9, 2026** | Production Android/iOS app IDs (`in.resalehub.app`), iOS photo/camera permissions, and OLX-style **Open Guest Browsing** across Web & Mobile. |
| **Dec 10, 2026** | **Multi-photo upload (up to 5 photos)** with client-side compression & bottom-right watermark, server-side database RLS hardening, guest contact-masking view, **Delete Account**, **Privacy Policy & Terms pages**, and **Nightly Automated DB Backups**. |
| **Dec 11, 2026** | Login & Sign-Up UX cleanup, password **Show/Hide** toggle, and complete **Fresher Manual QA Testing Kit**. |
| **Dec 12–13, 2026** | Multi-entry browser **Back/Forward** history (tabs, ads, categories), full-screen **Photo Lightbox**, refined watermark styling, **Master Functional Spec**, and **End-User Manual** (`.md` + `.docx`). |
| **Dec 14, 2026** | Platform-wide **Indian Rupee (`₹`)** switch, honest non-custodial P2P badges, in-app **Report Listing**, category **Sort By** dropdown, compressed **Profile Avatars**, mandatory **Description**, inline **Edit Profile**, and compact **My Account** redesign. |
| **Dec 15–16, 2026** | Shimmer loaders, **Grid/List toggle**, **Event Date & Budget filters**, category counts, *"Top Deal"* ribbon, visual savings bar, deposit-recovery indicator, photo reorder arrows & privacy tip, chat icebreakers/safety banner/mini-card/starred filter, character counters, desktop text selection, **Help & FAQs** accordion, **Block User**, **IST Auto-Expiry**, **Listing Views & Chats Stats**, **Founder Moderation Panel (`/admin`)**, **Mark as Transferred + Exit Analytics**, and **Continue with Google & Apple**. |
