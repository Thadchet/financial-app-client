# Financial Wallet

A Thai personal-finance app for iOS, built with Flutter. Record income and
expenses, track balances across accounts, and see spending by category and
over time. It works offline and can sync across devices with a Google
account.

## Features

- **Transactions:** add, edit and delete income and expenses, with undo.
- **Accounts:** several accounts (cash, bank and so on), each with its own
  balance.
- **Categories:** built-in and custom categories for each kind.
- **Reports:** totals, spending by category and trends by week, month or year.
- **Sync:** optional Google sign-in syncs data through Supabase.

## Run it

Needs Flutter 3.47 or later and Xcode.

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
flutter test
```

Without `env.json` the app runs in guest mode with local data only (see
below).

## Project layout

| Path | Contents |
| --- | --- |
| `lib/features/` | Screens and state, one folder per feature |
| `lib/db/` | Drift (SQLite) database and outbox |
| `lib/sync/` | Sync engine, Supabase backend, controller |
| `lib/ui/` | Theme, design tokens and shared widgets |
| `supabase/migrations/` | Server schema |
| `tool/make_icon.swift` | Draws the app icon and launch screen art |

## Google sign-in and sync

Data lives in SQLite on the device (offline-first). Signed-in Google users
also sync to Supabase: on launch, when the app returns to the foreground, a
few seconds after each change, and from "ซิงก์ตอนนี้" on the account screen.
Conflicts resolve by last edit wins. Without the config below the app runs
as guest-only and the Google button says sign-in isn't available yet.

The account chooser (design frame A2) is the system's own Google sheet,
shown by `google_sign_in`.

1. **Google Cloud Console**: create OAuth clients: **iOS**
   (`com.bosskung.financialWallet`), **Android** (`com.bosskung.financial_wallet`
   + SHA-1) and **Web** (the server client ID).
2. **Supabase**: create a project, then
   - run every file in `supabase/migrations/` in name order (sync, devices,
     delete_account) with `supabase db push`, or paste each into the SQL
     editor;
   - Authentication → Providers → Google: enable, put the Web and iOS client
     IDs in *Client IDs*, and turn on *Skip nonce checks* (needed for iOS).
3. `cp env.example.json env.json` and fill in all four values.
4. `cp ios/Flutter/Google.example.xcconfig ios/Flutter/Google.xcconfig` and set
   the reversed iOS client ID.
5. Run with `flutter run --dart-define-from-file=env.json`.

Sync code: `lib/sync/` (engine, Supabase backend, controller). Tests run the
engine against an in-memory server with the same rules as the SQL triggers.
