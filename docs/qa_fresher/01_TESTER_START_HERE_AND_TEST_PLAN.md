# ResaleHub — Tester Start Here & Test Plan

**Version 1.0** · For beginner manual testers (no coding knowledge needed)

Files in this kit:

| File | What it is |
|---|---|
| `01_TESTER_START_HERE_AND_TEST_PLAN.md` | This guide (read first) |
| `02_MANUAL_TEST_CASES.csv` | All test cases. Open in Excel / Google Sheets |
| `03_DEFECT_LOG.csv` | Where you write every bug you find |

---

## 1. About ResaleHub (in plain English)

ResaleHub is a marketplace where people **resell bookings they can no longer use** (hotel rooms, wedding venues, photographers, caterers, gyms, events) at a discount.

- **Seller** posts the booking as an "ad" with a price and the host's phone number.
- **Buyer** browses ads, chats with the seller, contacts the host, and the booking is handed over outside the app (by chat/phone).
- **Guests** (people not logged in) can look at ads but must **not** see the seller's name, the host's name, the host's phone number, the Google Maps link, or the chat.

Your job: use the app like a real person, try to break it, and write down exactly what you saw.

---

## 2. What to Test & Where

| Platform | Where | Notes |
|---|---|---|
| **Web (Desktop)** | https://resalehub.in in **Google Chrome** on a laptop | Main platform. Test everything here. |
| **Web (Mobile view)** | Same site, but open in Chrome on your phone, **or** press `F12` → click the phone/tablet icon (top-left of the panel) → pick "iPhone 12" | Layout changes below 768 px width (bottom menu bar appears). |
| **Android** | The installed **ResaleHub APK** | Ask your lead for the APK file. |
| **iOS** | TestFlight | **Mark every iOS cell `N/A`** if you do not have an iPhone, or if no TestFlight build has been shared yet. |

> **Screen differences you will see**
> - Desktop (wide): top menu bar → **Explore Deals · My Chats · My Ads · Account** + orange **+ Post Free Ad** + green **Log In**.
> - Mobile / Android (narrow): bottom bar → **Explore · Chats · Post Ad · My Ads · Account** (guests see **Log In** instead of **Account**).

> **Not built yet (do NOT report these as bugs):**
> - There is **no "Booking Proof" upload** in the app today.
> - There is **no "Delete profile photo"** button (you can only replace it).
> - There is **no in-app "Confirm Handover" button**; handover is agreed through chat/phone.
> - The App Store / Google Play buttons in the footer say *"coming soon"*.
> - iOS app may not exist yet.
>
> Test cases for these are not included, to avoid confusion.

---

## 3. Account Setup (do this before testing)

You need **three accounts** and **two browser windows**.

### 3.1 Two windows = two people at the same time

| Window | Who it is |
|---|---|
| **Normal Chrome window** | **Account A (Seller)** — logged in |
| **Incognito / Private window** (`Ctrl + Shift + N`) | **Guest** (not logged in) — or log in here as **Account B (Buyer)** |

Incognito remembers nothing, so it behaves like a different person on a different computer. Never log into Account A and Account B in the *same* window.

### 3.2 Create the accounts

Use a real email inbox you can open (Gmail "plus" addressing is a handy trick: `yourname+qa-a@gmail.com`, `yourname+qa-b@gmail.com`, `yourname+qa-c@gmail.com` all arrive in the same inbox).

| Account | Purpose | Name to use | Password to use |
|---|---|---|---|
| **A (Seller)** | Posts and edits ads | `QA Seller A` | `Test@1234` |
| **B (Buyer)** | Chats with Seller, checks restrictions | `QA Buyer B` | `Test@1234` |
| **C (Disposable)** | **Only** for the Delete Account test. Create it **right before** that test | `QA Delete C` | `Test@1234` |

Steps to create an account:
1. Open https://resalehub.in
2. Click **Log In** (top right) → click the **Sign Up** tab.
3. Fill **Full Name**, **Mobile Number** (`+91 98765 43210`), **Email Address**, **Create Password**.
4. Click **Create Free Account →**.

> If the app says *"Check your email and confirm your account before signing in."*, open your inbox, click the confirmation link, then log in.

### 3.3 Files to prepare on your computer / phone

| File name to save as | What it should be |
|---|---|
| `photo_small.jpg` | Any normal photo under 2 MB |
| `photo_8MB.jpg` | A photo between **8 and 10 MB** (a high-end phone camera photo) |
| `photo_12MB.jpg` | A photo **bigger than 10 MB** |
| `photo_bright.jpg` | A mostly white / very bright photo (to check the watermark is readable) |
| `photo_dark.jpg` | A mostly black / very dark photo |
| `photo_1.jpg` … `photo_6.jpg` | Six different small photos |
| `not_a_photo.pdf` | Any PDF file |

### 3.4 Test data rules

- Start every title you create with **`QA TEST`** so everyone can recognise test ads.
- **Delete your test ads** when you finish a cycle (this is also a test case).
- Dates: "pick a date at least 30 days from today" means the real calendar — do not copy a fixed date from the sheet.
- Prices in the app show a **$** sign. That is how it is today; it is not something for you to report unless your lead says so.

---

## 4. How to Fill Out the Test Sheet (`02_MANUAL_TEST_CASES.csv`)

Work **top to bottom, one row at a time**. For each row:

1. Read **Preconditions** — do those first.
2. Type the **Test Data** exactly as written (copy-paste it).
3. Follow **Step-by-Step Instructions** one number at a time.
4. Compare what you see with **Expected Result**.
5. Fill **Actual Result**, then the status columns (**Web / Android / iOS**).

### 4.1 Status meanings

| Status | Use it when |
|---|---|
| **PASS** | Everything in *Expected Result* happened exactly as written. |
| **FAIL** | Something different happened (wrong text, missing button, crash, wrong behaviour, spelling mistake that changes meaning). Raise a bug. |
| **BLOCKED** | You **cannot** run the test because something else is broken (e.g. you can't log in, so you can't test chat). Write *why* in Actual Result. |
| **NOT TESTED** | You have not run it yet. This is the starting value. |
| **N/A** | Does not apply on that device (e.g. iOS when you have no iPhone). |

### 4.2 How to write **Actual Result**

Write **what you actually saw on screen, in 1–2 simple sentences**. Never write just "working" / "not working" / "ok".

| ❌ Bad | ✅ Good |
|---|---|
| Working | After tapping "Log In to Account →" the home page opened and my name "QA Seller A" appeared top right. |
| Not working | Red message "Required" appeared under Resale Price even though I typed 650. |
| Failed | Nothing happened after tapping "Publish Resale Ad"; button stayed green and no message appeared for 30 seconds. |

### 4.3 Screenshot / video naming rule

`<TestID>_<Platform>_<Result>.png` (use `.mp4` for videos)

Examples:
- `RH-LST-001_Android_FAIL.png`
- `RH-GST-004_Web_FAIL.png`
- `RH-AUTH-003_Web_PASS.png` (only if the lead asks for pass evidence)

Put the file name in the **Screenshot / Video File** column. Always screenshot **FAIL** results. Include the full screen so the address bar / time are visible.

---

## 5. How to Report a Bug

Every FAIL gets one row in `03_DEFECT_LOG.csv`. Put the new **Bug ID** (`BUG-001`, `BUG-002`, …) in the **Bug ID** column of the test case row, too.

A good bug report answers: **Where? What did you do? What should happen? What happened?**

### ❌ Bad bug report
> **Title:** Post ad broken
> **Steps:** Try posting ad.
> **Actual:** It doesn't work.

Nobody can reproduce this.

### ✅ Good bug report
> **Title:** "Required" error shown on Resale Price although a valid price is typed
> **Device:** Windows 11, Chrome 126, https://resalehub.in
> **Steps:**
> 1. Log in as Account A.
> 2. Click "+ Post Free Ad".
> 3. Type `QA TEST Deluxe Room` in Listing Title.
> 4. Type `1000` in Original Total Price ($) and `650` in Your Resale Price ($).
> 5. Click "Publish Resale Ad".
>
> **Expected:** Ad is published; message "✓ Listing posted successfully!" appears.
> **Actual:** Red text "Required" appears under "Your Resale Price ($)" and nothing is published.
> **Screenshot:** `RH-LST-001_Web_FAIL.png`

Tips:
- One bug per row. Do not combine two problems.
- Say if it happens **every time** or **sometimes**.
- Mention the exact message text in quotes.

---

## 6. Priority & Release Gate Rules

### 6.1 Priority (how bad is the bug?)

| Level | Plain-English meaning | Examples |
|---|---|---|
| **P0 – Blocker** | App cannot be used or private data is exposed. **Stop testing and tell your lead immediately.** | App crashes on start; nobody can log in; a guest can see a host's phone number; Buyer B can edit Seller A's ad. |
| **P1 – Critical** | A main feature is broken, no workaround. | Cannot publish an ad; chat messages don't send; Delete Account doesn't work. |
| **P2 – Major** | Feature works partly, or a workaround exists. | Wrong error message; a filter shows wrong results; photo count wrong. |
| **P3 – Minor** | Cosmetic / small. | Typo; slightly misaligned button; colour looks off. |

### 6.2 Order of testing

1. **Smoke first.** Filter the CSV column **Smoke Test (YES/NO)** = `YES` and run **all** of those first (47 cases, about 2 hours on web; repeat the smoke cases on Android).
2. If **any Smoke case FAILS**, tell your lead **before** continuing — the build may be rejected.
3. Then run the remaining cases module by module.
4. Re-test every bug after the developer marks it **Fixed**.

### 6.3 Release gate (the rule your lead uses)

The build is **ready to release only if**:
- 100 % of **Smoke** cases are PASS
- **0 open P0** and **0 open P1** bugs
- No more than the agreed number of open P2 bugs (lead decides)
- All **RH-PRIV** (privacy) cases are PASS

---

## 7. Daily Checklist

- [ ] Both windows ready (normal = Account A, Incognito = Guest/Account B)
- [ ] Test files ready on laptop and phone
- [ ] Ran Smoke cases first
- [ ] Every FAIL has a screenshot, a Bug ID, and a row in the Defect Log
- [ ] Deleted my `QA TEST` ads at the end of the day
- [ ] Sent the sheet to my lead

## 8. Module Codes

| Code | Module |
|---|---|
| `RH-GST` | Guest browsing & hidden contact info |
| `RH-AUTH` | Sign up, login, password reset, logout |
| `RH-PROF` | Profile & avatar |
| `RH-LST` | Create / edit / delete listing & form checks |
| `RH-IMG` | Photos, cover photo & watermark |
| `RH-FEED` | Home feed, search, categories, listing details |
| `RH-CHAT` | Chat & booking handover |
| `RH-PRIV` | Privacy / "can the wrong person see or change this?" |
| `RH-COMP` | Delete Account & legal pages |
| `RH-EDGE` | Real-world situations (slow internet, back button, rotation, double tap) |
