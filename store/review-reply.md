# Reply to App Review: Guideline 2.1 Information Needed (1.0, Dec 6 2026)

Sent Dec 6 2026 with the screen recording, then resubmitted with build 1.0.0 (2).

Paste the text below as the reply in App Store Connect, attach the screen
recording, and also paste it into App Review Information > Notes.

## Screen recording checklist (physical iPhone, latest iOS)

Record with Control Center > Screen Recording. Start on the home screen.

1. Launch Money Crisis from the home screen.
2. Welcome screen: tap "ใช้งานแบบไม่ล็อกอิน" (guest mode).
3. Add an expense: tap +, enter an amount, pick a category and account, save.
4. Add an income the same way.
5. Open รายการ (transactions), then delete one entry and tap undo.
6. Open รายงาน (reports): switch week / month / year.
7. Open เพิ่มเติม (More): show accounts and categories.
8. Sign out of guest mode, then sign in with Google (account login flow).
9. Show the synced data, then เพิ่มเติม > "ลบบัญชีและข้อมูลทั้งหมด" and confirm
   (account deletion flow). Use a spare Google account for this part.

---

Hello App Review team,

Thank you for reviewing Money Crisis. A screen recording captured on a physical iPhone is attached. It starts at launch and shows the typical flow: guest mode, adding expenses, reports, Google sign-in, sync, account deletion, and signing out. The submission now uses build 1.0.0 (2), which also shows the app name Money Crisis on the sign-in prompts.

1. Screen recording: attached.

2. Purpose and audience: Money Crisis is a personal income and expense tracker for Thai-speaking individuals who want to see where their money goes each month. Users record income and expenses by category and account (cash, bank, e-wallet, credit card), see the month's balance and spending rate, and view weekly, monthly and yearly reports with a category breakdown and a 6-month comparison. It works offline, and optional Google sign-in adds backup and sync across the user's own devices.

3. Setup and access: No login credentials are needed. On the first screen tap the green text link "ใช้งานแบบไม่ล็อกอิน" (use without signing in). Every feature is available in this mode and data stays on the device. To test sign-in, tap "ดำเนินการต่อด้วย Google" on the first screen (or "เข้าสู่ระบบด้วย Google" in the More tab) and use any Google account. Signed-in users can delete their account and all server data from the More tab (เพิ่มเติม) > "ลบบัญชีและข้อมูลทั้งหมด".

4. External services:
- Google Sign-In: authentication (optional).
- Supabase: database that stores synced data for signed-in users.
There are no ads, analytics, payment processors or AI services.

5. Regional differences: None. The app functions the same in all regions. The interface is in Thai and amounts are shown in Thai baht.

6. Regulated industry: Not applicable. The app is a personal record-keeping tool only. It does not connect to banks, move money, give financial advice, or offer any financial product.

7. In-App Purchase: None. The app is free with no purchases or subscriptions.

Best regards,
Thadchet Kittichotikul

---

# Reply to App Review: Guideline 4.8 Login Services (1.0, Dec 7 2026)

Sent Dec 7 2026 at 3:44 PM and resubmitted with build 1.0.0 (3), which adds
Sign in with Apple. Text as sent:

Hello App Review team,

Thank you for the feedback. Build 1.0.0 (3) adds Sign in with Apple as an equivalent login option to Google Sign-In.

- The first screen now shows "ดำเนินการต่อด้วย Apple" (Continue with Apple) above "ดำเนินการต่อด้วย Google". Signed-out users can also choose Apple or Google from the More tab (เพิ่มเติม) > "เข้าสู่ระบบ".
- Sign in with Apple requests only the user's name and email, and supports Hide My Email.
- Users who sign in with Apple get the same backup, sync and account deletion as Google users.
- The welcome screenshot in the App Store listing has been updated to show the new login option.

As before, every feature also works without an account through "ใช้งานแบบไม่ล็อกอิน" (use without signing in).

Best regards,
Thadchet Kittichotikul
