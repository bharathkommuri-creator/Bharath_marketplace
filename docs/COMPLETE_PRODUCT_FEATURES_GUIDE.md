# ResaleHub — Complete Product & Features Guide (From Day 1 to Present)

**Coverage:** Complete Platform History (July 29, 2026 – December 16, 2026)  
**Product:** ResaleHub (`https://resalehub.in`) — Booking Transfer Marketplace  
**Platforms:** Web (Desktop & Mobile Browser), Android App, and iOS App  
**Audience:** Founders, Investors, Product & Operations Teams, QA Testers, Support Staff & Partners

---

## 1. Product Overview — What ResaleHub Does

Every year across India, people lose money on **non-refundable advance bookings**—hotel rooms, wedding & party venues, photographers, caterers, gym memberships, and event reservations—when their plans suddenly change.

**ResaleHub** (`https://resalehub.in`) is a cross-platform **Booking Transfer Marketplace** that solves this problem by connecting three parties transparently:

1. **Original Booking Holder (Seller):** Lists an unused non-refundable reservation at a discount to recover their advance deposit instead of losing 100% of what they paid.
2. **New Buyer:** Discovers genuine discounted reservations across India, chats directly with the seller, verifies transfer eligibility with the property or vendor, and saves big (`0%` platform commission).
3. **Service Provider / Host (Hotel, Venue, Vendor):** Confirms reservation validity by phone or reception visit and updates the guest name on the booking according to their policy.

> **Transparent Non-Custodial Model:** ResaleHub operates as a direct peer-to-peer discovery and communication platform. ResaleHub charges **₹0 commission**, does not hold buyer funds in escrow, and guides every buyer to verify reservation transferability directly with the official host before paying the seller.

---

## 2. Master Capability Matrix — Everything Built to Date (48 Features)

| Module | Complete Capabilities Built | Primary Users |
| :--- | :--- | :--- |
| **1. Cross-Platform App & Navigation** | Emerald Green & White brand design, adaptive Desktop Navbar & Mobile Bottom Bar, PWA & native Android/iOS icons, deep links (`/ad`, `/chat`, `/create-ad`, `/login`, `/admin`), multi-step browser Back/Forward history, desktop breadcrumbs, non-blocking offline retry strip | All Visitors |
| **2. Open Guest Browsing** | No-login-wall homepage (OLX/Quikr style), server-enforced masking of seller/host contact details for guests, on-demand login prompts with automatic return to the tapped ad or chat | New Visitors & Guests |
| **3. Location & Deal Discovery** | All-India + City/State location picker, 1-tap IP location auto-detection, 7 booking categories with live deal counts, keyword search, Grid/Compact List view toggle, Event Date & Max Budget (`₹`) filter modal, 6-way Sort dropdown, infinite scroll + shimmer loaders, countdown/urgency/freshness pills, *"Top Deal"* (`30%+ OFF`) ribbon, *"How It Works"* banner, anonymized *"Recently Transferred"* strip | Buyers |
| **4. Listing Details & Verification** | Multi-photo carousel + full-screen lightbox viewer, Indian Rupee (`₹`) visual price & savings bar, calendar countdown tile, expandable *"Read More"* descriptions, masked host desk phone reveal + copy/call/Google Maps actions, public seller profile page, multi-channel Share Ad modal, desktop text selection/copying | Buyers |
| **5. Seller Ad Posting & Editing** | Guided 3-section Post & Edit Ad screens, up to 5 photos per listing with automatic 1280px resize + subtle *"ResaleHub"* watermark + ~80–150 KB compression, cover photo picker + `<` `>` reordering + cloud image cleanup, privacy redaction reminder, live deposit-recovery calculator, color-coded character counters, *"Test"* Google Maps preview button | Sellers |
| **6. Seller Dashboard (`My Ads`) & Analytics** | Dedicated *My Ads* manager, live **Views & Chats** traction counters (excluding self-views), automatic midnight IST feed expiry, dimmed **`● Date Passed`** state + 1-tap **`Update Date`** re-listing, 1-click **`Mark Transferred`** modal + **`✓ Transferred`** locked state, persistent exit-reason analytics | Sellers & Founders |
| **7. Private Chat & Live Notifications** | Private 1-on-1 buyer–seller chat threads, instant message sending + real-time sync, unread message count badges, in-app pop-down notification banner with sound/haptics & mute toggle, 1-tap icebreaker chips, pinned listing mini-card, pinned top safety tip, past-date notice pill, *"Starred Messages"* filter, Copy/Delete message & Delete Conversation controls | Buyers & Sellers |
| **8. Accounts, Social Login & Profile** | Email & Password sign-up/login with Show/Hide toggle, mobile number capture, *"Continue with Google"* (Web/Android/iOS), *"Continue with Apple"* (iOS/macOS), Forgot Password reset & Resend Confirmation Email, auto-cropped ~25 KB profile photo upload/removal, inline *Edit Profile* with live seller-name sync, compact *My Account* layout, searchable 7-topic *Help & FAQs* accordion + safety guides | Registered Members |
| **9. Trust, UGC Safety & Moderation** | `100%` Indian Rupee (`₹`) formatting, honest non-custodial P2P badges, 6-reason *Report Listing* dialog with 1-step seller block option, *Block User* across ads/chats/profiles + *Blocked Users* manager, role-gated **Founder Moderation Panel (`/admin`)** with KPIs, Reports Queue takedowns, and 1-click listing verification/restore | All Users & Founders |
| **10. Legal, Hosting, Backups & QA** | In-app permanent *Delete Account*, hosted `/privacy.html` & `/terms.html` pages, live `https://resalehub.in` hosting & security headers, `in.resalehub.app` store identifiers, Sentry error & performance tracking, nightly automated DB backups, **62 automated tests**, Master Spec, End-User Manual & Fresher QA Kit | Operations & App Stores |

---

## 3. Module-by-Module Complete Feature Guide (Plain English)

### Module 1 — Brand Design, Cross-Platform Experience & Smart Navigation

1. **Unified Emerald Green & White Design System**
   - Built with a clean, trustworthy Emerald Green, Dark Forest, and Crisp Slate visual palette with readable Inter typography across desktop monitors, tablets, Android phones, and iPhones.

2. **Adaptive Desktop & Mobile Navigation Shell**
   - **Desktop Web (`>= 768px`):** Features a top navigation bar with the ResaleHub brand header (*"Booking Transfer Marketplace"*), quick navigation tabs (*Explore Deals*, *Chats* with unread badge, *My Ads*, *Account* or *Log In*), and a prominent **+ Post Free Ad** call-to-action button.
   - **Mobile App & Mobile Web (`< 768px`):** Features a thumb-friendly bottom bar with *Explore*, *Chats*, a raised center **+ Post Ad** button, *My Ads*, and *Log In* (for guests) or *Account* (for signed-in members).

3. **Shareable Deep Links Across Web & Mobile**
   - Direct URLs open specific screens cleanly—including `/ad?id=...` (any listing), `/chat?id=...` (protected chat), `/create-ad` (post listing), `/login`, and `/admin` (founder moderation)—while keeping the main app shell underneath so pressing Back never strands the visitor.

4. **Natural Web Browser Back & Forward History**
   - Selecting categories (like *Hotels* or *Venues*), switching tabs, or opening listing pages pushes real browser history entries so the browser's **Back** and **Forward** buttons move smoothly between previous views instead of closing the site.

5. **Desktop Breadcrumbs & Non-Blocking Offline Retry Banner**
   - **Breadcrumbs:** Desktop listing pages display `Explore > Category > Short Location > Listing Title` for instant 1-click return to the category or all deals.
   - **Offline Retry Strip:** Temporary network drops display a slim, non-blocking top bar (`"Connection issue — couldn't refresh latest data"`) with a 1-tap **Retry** button.

6. **Custom App Icons & Progressive Web App (PWA) Support**
   - Custom high-resolution ResaleHub launcher icons, adaptive Android icons, iOS icon sets, and web manifest/favicons so users can install ResaleHub on Android, iOS, or desktop/mobile home screens.

---

### Module 2 — Open Guest Browsing & Progressive Login

7. **Browse Without Forced Registration (OLX / Quikr Model)**
   - First-time visitors land directly on the live marketplace feed and can search, filter, sort, view photos, compare discounts, and read booking descriptions without creating an account first.

8. **Database-Enforced Contact Privacy for Guests**
   - While logged out, seller names, public seller profiles, venue/provider names, host phone numbers, Google Maps links, and chat actions are hidden—enforced **both** in the user interface ("Log in to see host details") and on the backend database view so contact details cannot be scraped anonymously.

9. **Contextual On-Demand Login**
   - Tapping **Log In**, **Post Ad**, **Chat with Seller**, or **Log In / Sign Up** on a listing opens the login screen and automatically returns the member to the exact page or action they started once signed in.

---

### Module 3 — Location Intelligence, Marketplace Feed & Deal Discovery

10. **All-India & City/State Location Picker with 1-Tap Auto-Detect**
    - Defaults to **All India** so visitors immediately see deals nationwide, with a 1-tap **Location Pill** that lets buyers pick major Indian cities/states or tap **Auto-Detect Location** (via HTTPS IP geolocation). Selected location preferences persist automatically across visits.

11. **7 Service Categories with Live Deal-Count Badges**
    - Supports **All**, **Hotels**, **Venues**, **Photography**, **Catering**, **Gyms**, **Events**, and **Others**. Each category pill displays a live matching deal count (e.g., `All (24)`, `Hotels (9)`).

12. **Instant Keyword Search**
    - Filters listings live as the buyer types, matching booking titles, neighborhoods/cities, and host/venue names (with a 1-tap clear button).

13. **Grid View & Compact List View Toggle**
    - Buyers can toggle between a rich photo **Grid View** (4 columns on desktop, 3 on tablet, 2 on mobile) and a scannable horizontal **Compact List View**; their choice is saved on their device.

14. **Event Date & Maximum Budget (`₹`) Filter Modal**
    - Lets buyers combine **Event Date Windows** (*Any Date*, *This Weekend*, *Next 7 Days*, *This Month*, or *Custom Date Range*) with **Maximum Budget** (*Under ₹5,000* up to *Under ₹50,000*, or any custom rupee cap). Active filters show a badge count on the **Filters** button and removable chips above the results.

15. **6-Way Category Sort Dropdown**
    - Choosing a category unlocks sorting by *Date Published*, *Relevance* (weighing search match, city match, discount, upcoming date, and freshness), *Price: Low to High*, *Price: High to Low*, *Discount: High to Low*, and *Event Date: Soonest First*.

16. **Infinite-Scroll Pagination & Shimmer Skeleton Loaders**
    - Loads deals in fast pages of 20 as the user scrolls, displaying smooth animated shimmer card skeletons on initial load instead of a jarring blank spinner.

17. **Urgency Countdowns, Freshness Labels & Auto *"Top Deal"* Ribbon**
    - Every deal card highlights time sensitivity (*Today*, *Tomorrow*, *In X days*), posting freshness (*Just now*, *Xh ago*, *New Today*, *Xd ago*), `% OFF` savings badge, and an automatic **Top Deal** ribbon whenever the discount is **30% or higher**.

18. ** Hero Trust Banner, *"How It Works"* Guide & Website Footer**
    - **Hero Banner:** Highlights ResaleHub's core promise—call property directly, chat & negotiate directly, and save big.
    - **How It Works Banner:** Explains the 3-step transfer journey clearly for first-time visitors.
    - **Footer:** Provides quick links to platform information, Terms of Use, Privacy Policy, and support.

19. **Anonymized *"Recently Transferred on ResaleHub"* Social-Proof Strip**
    - Displays real completed ResaleHub deals in a compact horizontal strip showing only **Category • City**, **Saved ₹X (Y% OFF)**, and relative age (`Today`, `2d ago`)—automatically hidden whenever zero completed deals exist.

---

### Module 4 — Listing Detail Screen, Host Verification & Social Sharing

20. **Swipeable Multi-Photo Carousel & Full-Screen Zoomable Lightbox**
    - Displays up to 5 photos with dot indicators and a `1/5` badge; clicking or tapping any photo opens a full-screen dark lightbox popup with zoom and left/right navigation.

21. **Visual Indian Rupee (`₹`) Price & Savings Breakdown**
    - Shows Original Booking Price, Seller Deposit Paid, Resale Asking Price (*"Settle directly with seller"*), exact rupees saved, `% OFF` pill, and a proportional two-segment visual bar comparing **You Pay** vs. **You Save**.

22. **Calendar-Tile Countdown Card**
    - Presents the reservation date as a visual calendar page (`DEC • SAT / 26`) beside the full date and a color-coded countdown badge (*Happening Today*, *Tomorrow*, *In X days*, or *Event date passed*).

23. **Expandable *"Read More / Show Less"* Descriptions & Desktop Text Copy**
    - Collapses descriptions longer than 3 lines with a smooth **Read More / Show Less** button so contact CTAs remain high on mobile screens.
    - Supports natural mouse text selection and copying across descriptions, host modals, desktop chat bubbles, and help dialogs without highlighting buttons.

24. **Host Contact Reveal, Google Maps Launch & Public Seller Profile**
    - **Contact Service Provider / Host Popup:** Keeps the host desk phone partially masked until the logged-in buyer taps **Show Number**, then offers **Copy Number**, **Call Host**, and **Google Maps** venue navigation, paired with a safety checklist.
    - **Public Seller Profile:** Tapping a seller's name opens their member profile showing join date, non-custodial P2P trust badges (*Direct P2P Member*, *Verify with Host Directly*), and their active listings.

25. **Multi-Channel Share Ad Modal**
    - 1-click sharing via **WhatsApp**, **Telegram**, **Facebook**, **X (Twitter)**, **Email**, or **Copy Direct Link** (using `https://resalehub.in/ad?id=...` with formatted `₹` price and savings).

---

### Module 5 — Seller Ad Creation, Multi-Photo Pipeline & Editing

26. **Guided 3-Section Create & Edit Listing Forms**
    - Organizes ad posting into clear sections: **1. Basic Listing Information** (Category, Title, Event Date, Description), **2. Service Provider / Host Details** (Property/Vendor Name, Mandatory 7–15 Digit Host Phone, City/Area chips + Auto-Detect + manual input, optional Google Maps link), and **3. Pricing & Photos** (Original Price `₹`, Deposit Paid `₹`, Resale Price `₹`, Reason for Reselling, and Listing Photos).

27. **Up to 5 Photos with Automatic Compression, Watermark & Reordering**
    - Accepts raw camera photos up to 10 MB, resizes them to max 1280px, bakes a clean semi-transparent **"ResaleHub"** watermark in the bottom-right corner, and compresses each image to ~80–150 KB across Web, Android, and iOS.
    - Sellers can pick a custom **Cover** photo, reorder thumbnails left/right (`<` / `>`), or remove photos (automatically deleting unused files from cloud storage).
    - Displays a built-in **Privacy Tip** advising sellers to blur booking PINs, QR codes, and personal phone numbers on receipt screenshots.

28. **Live Deposit-Recovery & Buyer-Savings Calculator**
    - Calculates buyer discount and deposit recovery live as numbers are typed (e.g., *"Buyers save ₹14,000 (42% OFF) • You recover 95% of your ₹20,000 deposit"*), collapsing cleanly if numbers are incomplete.

29. **Color-Coded Character Counters & *"Test"* Google Maps Preview**
    - **Live Counters:** Soft character pills on *Title* (`10–75`), *Description* (`up to 3,000`), and *Reason for Reselling* (`10–200`) shift from slate → warm amber near the limit → red when over limit, without silently truncating existing text during edits.
    - **Map Link Tester:** A live **Test** button inside the Google Maps URL box lets sellers preview their venue link externally before saving.

---

### Module 6 — Seller Dashboard (`My Ads`), Stats, Auto-Expiry & Deal Closing

30. **Dedicated *"My Ads"* Management Dashboard**
    - Gives sellers a unified dashboard showing active, transferred, and date-passed counts, responsive desktop/mobile ad cards, quick **+ Post New Ad** button, and View / Share / Mark Transferred / Edit / Delete controls.

31. **Live Listing Views & Chat Traction Counters**
    - Displays `<N> views • <M> chats` on every seller ad card (with pull-to-refresh and 1-click **Refresh Stats**), counting distinct buyer chat threads while ignoring the seller's own views and duplicate opens in the same session.

32. **Automatic Midnight IST Expiry & 1-Tap *"Update Date"* Re-Listing**
    - Listings stay live in the public feed through **11:59:59 PM IST** on the event date and automatically vanish from public search after midnight IST.
    - Expired ads remain visible to the seller in **My Ads** with a dimmed **`● Date Passed`** badge and an **`Update Date`** action so rescheduled bookings can be re-listed in seconds.

33. **1-Click *"Mark as Transferred"* & Persistent Exit Analytics**
    - **Mark Transferred:** Sellers closing a deal select *Transferred on ResaleHub* or *Transferred outside ResaleHub* (plus an optional feedback note). The ad immediately leaves the active feed, hides private host contact fields from external viewers, shows a **`✓ Transferred`** badge in *My Ads* with editing disabled, and preserves existing chat history.
    - **Structured Delete Survey & Analytics:** Deleting an ad (*Host refunded / rescheduled*, *Decided to use it myself*, *Transferred elsewhere*, *Other*) snapshots anonymized closing metrics into a permanent analytics table that survives hard deletion.

---

### Module 7 — Private 1-on-1 Chat & Real-Time Notifications

34. **Private Scoped Buyer–Seller Conversations**
    - Each buyer inquiry creates a private 1-on-1 conversation thread (`{listingId}_{buyerId}`) accessible only to that buyer and the listing's seller—never exposed to other buyers.

35. **Instant Optimistic Messaging, Realtime Sync & Unread Badges**
    - Messages appear immediately on tap and sync live via real-time subscriptions plus a 15-second fallback poller, powering live unread count badges on the **Chats** tab and individual conversation rows.

36. **In-App Pop-Down Notification Banner & Notification Toggle**
    - New incoming messages trigger an interactive top banner (with haptic/sound feedback) when the user is on another screen; tapping it jumps straight to the conversation. Members can mute or enable notifications anytime in **My Account**.

37. **Chat Icebreakers, Pinned Listing Mini-Card, Safety Strip & Starred Filter**
    - **1-Tap Icebreaker Chips:** 4 pre-written buyer questions appear on brand-new threads and pre-fill the input box for easy editing.
    - **Pinned Listing Mini-Card:** Keeps the ad thumbnail, title, `₹` asking price, `% OFF`, and booking date pinned below the chat header (working seamlessly even after an ad expires or transfers).
    - **Pinned Safety Tip & Past-Date Pill:** Reminds buyers to verify transfer eligibility with reception before paying, and displays a muted notice if the booking date has passed.
    - **Message Actions & Starred Filter:** Long-pressing a message allows **Copy**, **Star / Unstar**, or **Delete** (own messages), paired with a 1-tap **Starred Messages** filter in the chat toolbar and a **Delete Conversation** option.

---

### Module 8 — Authentication, Social Sign-In & Profile Management

38. **Email & Password Auth, Show/Hide Password & Account Recovery**
    - Clean **Log In** and **Sign Up** tabs capturing Full Name, Mobile Number (`7–15` digits), Email, and Password with a **Show / Hide** password button, friendly error translations, **Forgot Password** reset emails (with in-app new-password recovery screen), and **Resend Confirmation Email**.

39. **"Continue with Google" & "Continue with Apple"**
    - 1-tap **Continue with Google** across Web, Android, and iOS, plus native **Continue with Apple** on iOS/macOS (App Store Guideline 4.8 compliant, equal 48px button prominence, automatic first-login Apple name capture, OAuth avatar/name sync, and deep-link return).

40. **Auto-Shrunk Profile Photos (~25 KB) & Inline Edit Profile**
    - **Profile Photo Manager:** Upload from camera/gallery or remove current photo; avatars are center-cropped and shrunk to ~25 KB automatically.
    - **Inline Edit Profile:** Edit Full Name and Mobile Number right inside the compact **My Account** card, immediately syncing the updated seller name across active listings.

41. **Interactive Searchable *"Help & FAQs"* & Non-Custodial Safety Guides**
    - Includes a responsive **Help & FAQs** modal with instant keyword search, 7 expandable ResaleHub Q&A topics, direct support email action, and dedicated *Direct Handover & Safety Guide* and *Service Provider Verification* dialogs.

---

### Module 9 — Trust, UGC Safety & Founder Moderation (`/admin`)

42. **In-App *"Report Listing"* Flow (Apple Guideline 1.2 & Google Play UGC)**
    - Logged-in buyers can report suspicious, duplicate, non-transferable, or inaccurate listings across 6 categories with optional details, duplicate-report handling, and a 1-click *"Also block this seller"* option on completion.

43. **Full *"Block User"* & *"Blocked Users"* Management**
    - Members can block another user from a listing page, chat menu, report confirmation, or public profile. Blocking **immediately** removes all of that user's ads, chats, and unread counts without a page refresh, blocks new messages at the database layer in both directions, and can be undone in 1 tap via **My Account → Blocked Users**.

44. **Role-Gated Founder Moderation Panel (`/admin`)**
    - Accessible via **My Account → Founder Moderation Panel** or `/admin` strictly for database-flagged admin accounts (with a database trigger preventing privilege self-escalation, and an *"Access Restricted"* screen for everyone else).
    - Provides live moderation KPIs (*Open Reports*, *Resolved / Dismissed*, *Active*, *Taken Down*), a **Reports Queue** (*Preview Listing*, *Take Down Listing* with admin notes, *Dismiss*), and a searchable **Listings & Verification** console (*Verified* toggle switch, *Take Down*, and *Restore*).

---

### Module 10 — Legal Compliance, Hosting, Backups & Quality Assurance

45. **Self-Service *"Delete Account"* & Hosted Legal Policies**
    - **Delete Account:** Permanent two-step confirmation under **My Account** that deletes the user's storage files, listings, and authentication record cleanly via a secure server RPC (satisfying Apple Guideline 5.1.1(v) and Google Play Data Safety).
    - **Public Legal Pages:** Standalone, always-accessible **Privacy Policy** (`/privacy.html`) and **Terms of Use** (`/terms.html`).

46. **Live Web Hosting (`resalehub.in`), Store IDs & Crash Monitoring**
    - Deployed live at `https://resalehub.in` on Netlify with SPA deep-link routing, security headers, compile-time environment injection, production `in.resalehub.app` Android/iOS package & bundle identifiers, and **Sentry** crash + performance monitoring.

47. **Automated Nightly Database Backups**
    - Scheduled GitHub Actions workflow runs automated nightly database backups so production marketplace data is protected continuously.

48. **62 Automated Tests & Complete Product / User / QA Documentation Suite**
    - Backed by **62 passing unit and widget tests** verifying pricing, watermarking, auth validation, navigation history, guest privacy masking, user blocking, IST midnight expiry, view/chat stats, admin gating, exit analytics, and social login buttons—alongside the *Master Functional Spec*, *End-User Manual*, and *Fresher Manual QA Testing Kit*.

---

## 4. Complete Project Evolution Timeline (July 2026 – December 2026)

| Phase | Timeframe | Key Milestones Achieved |
| :--- | :--- | :--- |
| **Phase 1: Foundation & Core Marketplace** | **Late July 2026** | Initial Flutter architecture, Emerald Green & White Material 3 theme, Supabase backend integration, core data models (*Profiles*, *Bookings*, *Listings*, *Transfer Chats*), initial home feed, listing cards, category selector, and *How It Works* banner. |
| **Phase 2: Production Backend, Chat & Mobile Setup** | **August 2026** | Upgraded from prototype data to live Supabase PostgreSQL CRUD, seller *Create & Edit Listing* flows, *My Ads* dashboard with delete survey, private 1-on-1 buyer–seller chat threads, location detection & city picker, Android app configuration, and early security fixes. |
| **Phase 3: Live Notifications, Branding & Custom Domain** | **September – November 2026** | Real-time chat notifications with in-app pop-down banner & unread badges, full Android/iOS/Web custom ResaleHub icon sets & PWA manifest, multi-platform *Share Ad* modal, local WASM/SPA preview server, and live deployment on `https://resalehub.in`. |
| **Phase 4: Open Guest Mode, Multi-Photo Pipeline & Store Compliance** | **December 5 – 13, 2026** | Production `in.resalehub.app` Android/iOS IDs, OLX-style **Open Guest Browsing** with server-side contact masking, **5-photo upload pipeline** (client-side compression, bottom-right watermark & full-screen lightbox), **Delete Account**, `/privacy.html` & `/terms.html`, **Nightly DB Backups**, multi-step browser **Back/Forward** history, password Show/Hide, Fresher QA Kit, Master Spec & User Manual. |
| **Phase 5: Trust, Discovery Polish, Analytics, Admin & Social Login** | **December 14 – 16, 2026** | Platform-wide **Indian Rupee (`₹`)** standardization, non-custodial P2P copy, *Report Listing* & *Block User*, ~25 KB profile avatars & inline *Edit Profile*, Grid/List toggle, Event Date & Budget filters, 6-way Sort, shimmer loaders, savings & deposit-recovery bars, chat icebreakers/mini-card/safety strip/starred filter, *Help & FAQs* accordion, **IST Auto-Expiry**, **Views & Chats Stats**, **Founder Moderation Panel (`/admin`)**, **Mark as Transferred + Exit Analytics**, and **Continue with Google & Apple** (**62/62 tests passing**). |
