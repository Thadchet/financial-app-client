# App Store listing: Money Crisis

Text to paste into App Store Connect (app 6843090044, Thai primary language).
Fields marked TODO need your input.

## App information

| Field | Value |
| --- | --- |
| Name | Money Crisis |
| Subtitle (30 chars max) | จดรายรับรายจ่าย ง่ายในทุกบาท |
| Primary category | Finance |
| Secondary category | Productivity (optional) |
| Age rating | 4+ (answer "None" to every question) |
| Price | Free |
| Privacy Policy URL | https://thadchet.github.io/financial-app-client/privacy.html |
| Support URL | https://thadchet.github.io/financial-app-client/ |
| Copyright | 2026 Thadchet Kittichotikul |

## Version 1.0 page

**Promotional text (170 chars max)**

จดรายรับรายจ่ายได้ในไม่กี่วินาที ดูว่าเงินไปไหนด้วยกราฟรายเดือน ใช้ได้แม้ไม่มีเน็ต และซิงก์ทุกเครื่องด้วยบัญชี Apple หรือ Google

**Description**

Money Crisis ช่วยให้คุณรู้ว่าเงินแต่ละบาทไปอยู่ที่ไหน

จดรายจ่ายและรายรับได้ในไม่กี่แตะ เลือกหมวด เลือกบัญชี แล้วบันทึก จบ

• หน้าหลักบอกยอดคงเหลือเดือนนี้ รายรับ รายจ่าย และใช้ไปแล้วกี่เปอร์เซ็นต์ของรายรับ
• แยกหลายบัญชี เช่น เงินสด บัญชีธนาคาร e-Wallet และบัตรเครดิต แต่ละบัญชีมียอดของตัวเอง
• หมวดหมู่พร้อมใช้ และเพิ่มหมวดของคุณเองได้
• รายงานรายสัปดาห์ รายเดือน และรายปี ดูสัดส่วนรายจ่ายตามหมวด และเทียบย้อนหลัง 6 เดือน
• ลบผิดก็กดเลิกทำได้
• ใช้งานได้แม้ไม่มีอินเทอร์เน็ต ข้อมูลเก็บไว้ในเครื่อง
• ล็อกอินด้วย Apple หรือ Google เพื่อสำรองข้อมูลและซิงก์หลายเครื่อง หรือใช้แบบไม่ล็อกอินก็ได้
• ลบบัญชีและข้อมูลทั้งหมดได้เองจากในแอป

ไม่มีโฆษณา ไม่ขายข้อมูล

**Keywords (100 chars max, comma separated)**

รายรับรายจ่าย,บัญชี,การเงิน,จดเงิน,ออมเงิน,งบประมาณ,ค่าใช้จ่าย,wallet,expense,budget

**What's New**

เวอร์ชันแรก

## Screenshots

App Store Connect now asks for one iPhone set at 6.3" (1206 × 2622) and scales
it for other sizes. `store/screenshots-6.3/` holds that set (uploaded);
`store/screenshots/` keeps the 1320 × 2868 originals. No iPad screenshots are
needed because the app is iPhone-only.

## App Review information

- Sign-in required: **No**. Reviewers can tap "ใช้งานแบบไม่ล็อกอิน (เก็บข้อมูลในเครื่อง)"
  to use every feature without an account.
- Notes for the reviewer (English):

  > Money Crisis is a personal income and expense tracker. All features work
  > without an account: on the first screen tap the green text link
  > "ใช้งานแบบไม่ล็อกอิน" (use without signing in). Signing in with Apple or Google is
  > optional and only adds backup and sync across devices. Signed-in users can
  > delete their account and all data from the More tab (เพิ่มเติม) >
  > "ลบบัญชีและข้อมูลทั้งหมด".

- Contact: TODO your name, phone and email (only Apple sees these).

## App Privacy answers

Data collection: **Yes**, only when the user signs in with Apple or Google.

| Data type | Collected | Linked to user | Tracking | Purpose |
| --- | --- | --- | --- | --- |
| Contact Info > Email Address | Yes | Yes | No | App Functionality |
| Contact Info > Name | Yes | Yes | No | App Functionality |
| Identifiers > User ID | Yes | Yes | No | App Functionality |
| Financial Info > Other Financial Info (entries, accounts, categories) | Yes | Yes | No | App Functionality |
| Other Data > device name and platform (devices screen) | Yes | Yes | No | App Functionality |

No tracking, no advertising, no analytics, no third-party SDKs beyond Google
Sign-In, Sign in with Apple and Supabase (the sync backend).

## Export compliance

`ITSAppUsesNonExemptEncryption` is set to false in Info.plist (HTTPS only), so
App Store Connect doesn't ask on each build.
