// UI strings in Thai and English, side by side.
//
// Read them through [tr] (e.g. `tr.save`). The app sets [S.current] from the
// language setting and rebuilds the whole tree when it changes, so widgets
// don't need to listen for it. Defaults to Thai.

import 'package:flutter/material.dart' show ThemeMode;

import '../features/reports/report_period.dart';

enum AppLanguage {
  th('th'),
  en('en');

  const AppLanguage(this.code);

  /// Stored in the kv table and used as the Flutter locale.
  final String code;

  static AppLanguage fromCode(String? code) =>
      code == 'en' ? AppLanguage.en : AppLanguage.th;
}

/// Current UI strings. Short for `S.current`.
S get tr => S.current;

class S {
  const S._(this.language);

  static const th = S._(AppLanguage.th);
  static const en = S._(AppLanguage.en);

  static S current = th;

  static S of(AppLanguage l) => l == AppLanguage.en ? en : th;

  final AppLanguage language;
  bool get isEn => language == AppLanguage.en;

  String _t(String th, String en) => isEn ? en : th;
  static String _items(int n) => n == 1 ? 'item' : 'items';

  // ── Language setting ──
  String get languageLabel => _t('ภาษา', 'Language');
  String get languageThai => 'ไทย';
  String get languageEnglish => 'English';
  String get languageName => _t('ไทย', 'English');

  // ── Theme setting ──
  String get themeLabel => _t('ธีม', 'Theme');
  String themeName(ThemeMode m) => switch (m) {
    ThemeMode.system => _t('ตามเครื่อง', 'System'),
    ThemeMode.light => _t('สว่าง', 'Light'),
    ThemeMode.dark => _t('มืด', 'Dark'),
  };

  String get comingNextVersion => _t(
    'ฟีเจอร์นี้จะมาในเวอร์ชันถัดไป',
    'This feature is coming in the next version',
  );
  String get signInUnavailable => _t(
    'ยังเข้าสู่ระบบไม่ได้ในเวอร์ชันนี้',
    'Sign-in isn\'t available in this version',
  );
  String get signInFailed =>
      _t('เข้าสู่ระบบไม่สำเร็จ ลองอีกครั้ง', 'Couldn\'t sign in. Try again');
  String get myAccount => _t('บัญชีของฉัน', 'My account');
  String get syncUnavailable => _t(
    'ยังซิงก์ไม่ได้ในเวอร์ชันนี้',
    'Sync isn\'t available in this version',
  );
  String get syncFailedCheckNet => _t(
    'ซิงก์ไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
    'Couldn\'t sync. Check your connection and try again',
  );
  String get settings => _t('การตั้งค่า', 'Settings');
  String get currency => _t('สกุลเงิน', 'Currency');
  String get cycleStartDay => _t('วันเริ่มรอบเดือน', 'Cycle start day');
  String dayOfMonth(int d) => _t('วันที่ $d', 'Day $d');
  String get accountsAndWallets =>
      _t('บัญชีและกระเป๋าเงิน', 'Accounts & wallets');
  String get categories => _t('หมวดหมู่', 'Categories');
  String get notifications => _t('การแจ้งเตือน', 'Notifications');
  String get comingSoon => _t('เร็วๆ นี้', 'Soon');
  String get dataAndSecurity => _t('ข้อมูลและความปลอดภัย', 'Data & security');
  String get exportCsv => _t('ส่งออกข้อมูล (CSV)', 'Export data (CSV)');
  String get signedInDevices =>
      _t('อุปกรณ์ที่เข้าสู่ระบบ', 'Signed-in devices');
  String get notAvailableYet =>
      _t('ยังไม่พร้อมใช้งานในเวอร์ชันนี้', 'Not available in this version');
  String get faceIdLock => _t('ล็อกแอปด้วย Face ID', 'Lock app with Face ID');
  String get account => _t('บัญชี', 'Account');
  String get deleteAccountQ =>
      _t('ลบบัญชีและข้อมูลทั้งหมด?', 'Delete account and all data?');
  String get deleteAllDataQ => _t('ลบข้อมูลทั้งหมด?', 'Delete all data?');
  String get deleteAccountAll =>
      _t('ลบบัญชีและข้อมูลทั้งหมด', 'Delete account and all data');
  String get deleteAllData => _t('ลบข้อมูลทั้งหมด', 'Delete all data');
  String get signOutQ => _t('ออกจากระบบ?', 'Sign out?');
  String signOutPendingBody(int n) => _t(
    'ข้อมูลในเครื่องนี้จะถูกล้าง มี $n รายการที่ยังไม่ได้ซิงก์และจะหายไป',
    'Data on this device will be cleared. $n unsynced ${_items(n)} will be lost',
  );
  String get signOutBody => _t(
    'ข้อมูลในเครื่องนี้จะถูกล้าง เข้าสู่ระบบอีกครั้งเพื่อดึงข้อมูลกลับมา',
    'Data on this device will be cleared. Sign in again to get it back',
  );
  String get signOut => _t('ออกจากระบบ', 'Sign out');
  String get signIn => _t('เข้าสู่ระบบ', 'Sign in');
  String get deleteAccountBody => _t(
    'บัญชีจะถูกลบจากเซิร์ฟเวอร์ พร้อมรายการ หมวดหมู่ และการตั้งค่าทั้งหมดในทุกอุปกรณ์ และกู้คืนไม่ได้',
    'Your account will be deleted from the server with all transactions, categories and settings on every device. This can\'t be undone',
  );
  String get deleteAllBody => _t(
    'รายการ หมวดหมู่ และการตั้งค่าทั้งหมดจะถูกลบ และกู้คืนไม่ได้',
    'All transactions, categories and settings will be deleted. This can\'t be undone',
  );
  String get continue_ => _t('ดำเนินการต่อ', 'Continue');
  String get confirmAgain => _t('ยืนยันอีกครั้ง', 'Confirm again');
  String get deleteFinalBody => _t(
    'ลบแล้วกู้คืนไม่ได้ แอปจะกลับไปหน้าเริ่มต้น',
    'This can\'t be undone. The app will return to the start screen',
  );
  String get deleteAll => _t('ลบทั้งหมด', 'Delete all');
  String get deleteServerFailed => _t(
    'ลบข้อมูลบนเซิร์ฟเวอร์ไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
    'Couldn\'t delete server data. Check your connection and try again',
  );
  String get setYourName => _t('ตั้งชื่อของคุณ', 'Set your name');
  String get connectedGoogle =>
      _t('เชื่อมต่อกับ Google', 'Connected with Google');
  String get connectedApple => _t('เชื่อมต่อกับ Apple', 'Connected with Apple');
  String get guestMode => _t('ใช้งานแบบไม่ล็อกอิน', 'Using without sign-in');
  String get syncing => _t('กำลังซิงก์…', 'Syncing…');
  String get syncNow => _t('ซิงก์ตอนนี้', 'Sync now');
  String get syncFailedRetry => _t(
    'ซิงก์ไม่สำเร็จ จะลองใหม่อัตโนมัติ',
    'Sync failed. Will retry automatically',
  );
  String get tryAgain => _t('ลองอีกครั้ง', 'Try again');
  String pendingSync(int? n) => _t('รอซิงก์ $n รายการ', '$n waiting to sync');
  String get allSynced => _t('ซิงก์ครบแล้ว', 'All synced');
  String lastSynced(String t) => _t('ซิงก์ล่าสุด $t', 'Last synced $t');
  String get localOnly => _t(
    'ข้อมูลเก็บในเครื่องนี้เท่านั้น',
    'Data is stored on this device only',
  );
  String get signInToBackup =>
      _t('เข้าสู่ระบบเพื่อสำรองและซิงก์ข้อมูล', 'Sign in to back up and sync');
  String get displayName => _t('ชื่อที่แสดง', 'Display name');
  String get nameHint => _t('เช่น สมชาย', 'e.g. Alex');
  String get save => _t('บันทึก', 'Save');
  String get thisDevice => _t('อุปกรณ์นี้', 'This device');
  String get cash => _t('เงินสด', 'Cash');
  String get bankAccount => _t('บัญชีธนาคาร', 'Bank account');
  String get creditCard => _t('บัตรเครดิต', 'Credit card');
  String owed(String a) => _t('ยอดค้าง $a', 'Owed $a');
  String get nothingOwed => _t('ไม่มียอดค้าง', 'Nothing owed');
  String get other => _t('อื่นๆ', 'Other');
  String get cancel => _t('ยกเลิก', 'Cancel');
  String get pickColor => _t('เลือกสี', 'Pick a color');
  String get colorTooLight => _t(
    'สีอ่อนมาก ไอคอนอาจมองเห็นไม่ชัด',
    'Very light color. The icon may be hard to see',
  );
  String get useThisColor => _t('ใช้สีนี้', 'Use this color');
  String get customColor => _t('เลือกสีเอง', 'Custom color');
  String get tabHome => _t('หน้าหลัก', 'Home');
  String get tabTransactions => _t('รายการ', 'Transactions');
  String get tabReports => _t('รายงาน', 'Reports');
  String get tabMore => _t('เพิ่มเติม', 'More');
  String get continueApple =>
      _t('ดำเนินการต่อด้วย Apple', 'Continue with Apple');
  String get continueGoogle =>
      _t('ดำเนินการต่อด้วย Google', 'Continue with Google');
  String get mainCurrency => _t('สกุลเงินหลัก', 'Main currency');
  String get thbName => _t('฿ บาทไทย (THB)', '฿ Thai baht (THB)');
  String get onlyThb =>
      _t('ตอนนี้รองรับเงินบาทเท่านั้น', 'Only Thai baht is supported for now');
  String get cycleDayHelp => _t(
    'เช่น เงินเดือนออกวันที่ 25 เลือก 25 แล้วรอบจะนับวันที่ 25 ถึง 24 ของเดือนถัดไป',
    'E.g. if you get paid on the 25th, pick 25 and each cycle runs from the 25th to the 24th of the next month',
  );

  String get hello => _t('สวัสดี', 'Hello');
  String helloName(String n) => _t('สวัสดี, $n', 'Hello, $n');
  String get leftThisMonth => _t('คงเหลือเดือนนี้', 'Left this month');
  String get income => _t('รายรับ', 'Income');
  String get expense => _t('รายจ่าย', 'Expense');
  String get noIncomeThisCycle =>
      _t('ยังไม่มีรายรับในรอบนี้', 'No income this cycle yet');
  String get noTxThisCycle =>
      _t('ยังไม่มีรายการในรอบนี้', 'No transactions this cycle yet');
  String spentOfIncome(int p) =>
      _t('ใช้ไปแล้ว $p% ของรายรับ', 'Spent $p% of income');
  String daysLeft(int n) =>
      _t('เหลือ $n วัน', n == 1 ? '1 day left' : '$n days left');
  String get moneyTools => _t('เครื่องมือการเงิน', 'Money tools');
  String get incomeExpense => _t('รายรับ-จ่าย', 'Cash flow');
  String get budgets => _t('งบประมาณ', 'Budgets');
  String get savings => _t('เงินออม', 'Savings');
  String get investing => _t('ลงทุน', 'Investing');
  String labelSoon(String l) => _t('$l (เร็วๆ นี้)', '$l (soon)');
  String get recentTx => _t('รายการล่าสุด', 'Recent transactions');
  String get seeAll => _t('ดูทั้งหมด', 'See all');
  String get noTxYetTapPlus => _t(
    'ยังไม่มีรายการ\nกด + เพื่อจดรายการแรก',
    'No transactions yet\nTap + to add your first',
  );
  String get enterAccountName => _t('ใส่ชื่อบัญชี', 'Enter an account name');
  String nameTooLong(int n) =>
      _t('ชื่อยาวได้ไม่เกิน $n ตัวอักษร', 'Name can be up to $n characters');
  String get accountNameTaken =>
      _t('มีบัญชีชื่อนี้อยู่แล้ว', 'An account with this name already exists');
  String get enterValidAmount =>
      _t('ใส่จำนวนเงินให้ถูกต้อง', 'Enter a valid amount');
  String get cantDeleteAccount =>
      _t('ลบบัญชีนี้ไม่ได้', 'Can\'t delete this account');
  String get needOneAccount => _t(
    'ต้องมีอย่างน้อย 1 บัญชี เพิ่มบัญชีอื่นก่อนแล้วค่อยลบบัญชีนี้',
    'You need at least one account. Add another account before deleting this one',
  );
  String get ok => _t('ตกลง', 'OK');
  String deleteAccountNamedQ(String n) =>
      _t('ลบบัญชี "$n"?', 'Delete account "$n"?');
  String get deleteAccountKeepsTx => _t(
    'รายการเดิมของบัญชีนี้ยังอยู่ แต่จะเลือกบัญชีนี้ไม่ได้อีก',
    'Existing transactions stay, but you won\'t be able to pick this account again',
  );
  String get delete => _t('ลบ', 'Delete');
  String accountDeleted(String n) => _t('ลบบัญชี $n แล้ว', 'Deleted $n');
  String get undo => _t('เลิกทำ', 'Undo');
  String get editAccount => _t('แก้ไขบัญชี', 'Edit account');
  String get addAccount => _t('เพิ่มบัญชี', 'Add account');
  String get type => _t('ประเภท', 'Type');
  String get name => _t('ชื่อ', 'Name');
  String get hintCash => _t('เช่น เงินสด', 'e.g. Cash');
  String get hintEwallet =>
      _t('เช่น TrueMoney Wallet', 'e.g. TrueMoney Wallet');
  String get hintBank => _t('เช่น กสิกรไทย ออมทรัพย์', 'e.g. KBank savings');
  String get hintCredit => _t('เช่น KTC Visa', 'e.g. KTC Visa');
  String get owedNow => _t('ยอดค้างตอนนี้', 'Amount owed now');
  String get balanceNow => _t('ยอดเงินตอนนี้', 'Balance now');
  String get owedHelp => _t(
    'ยอดที่ยังไม่ได้จ่ายบัตรก่อนเริ่มจดในแอป',
    'Unpaid card balance before you started using the app',
  );
  String get balanceHelp => _t(
    'ยอดก่อนเริ่มจดในแอป รายการต่อจากนี้จะบวกลบจากยอดนี้',
    'Balance before you started using the app. New transactions add to or subtract from it',
  );
  String get color => _t('สี', 'Color');
  String get deleteAccount => _t('ลบบัญชี', 'Delete account');
  String get addTx => _t('เพิ่มรายการ', 'Add transaction');
  String get editTx => _t('แก้ไขรายการ', 'Edit transaction');
  String get txNotFound => _t('ไม่พบรายการนี้', 'Transaction not found');
  String get deleteTxQ => _t('ลบรายการนี้?', 'Delete this transaction?');
  String get deleteTxBody => _t(
    'ยอดเงินในบัญชีและรายงานจะถูกคำนวณใหม่',
    'Account balances and reports will be recalculated',
  );
  String get txDeleted => _t('ลบรายการแล้ว', 'Transaction deleted');
  String get saveChanges => _t('บันทึกการแก้ไข', 'Save changes');
  String get saveTx => _t('บันทึกรายการ', 'Save transaction');
  String get close => _t('ปิด', 'Close');
  String get deleteTx => _t('ลบรายการ', 'Delete transaction');
  String get amount => _t('จำนวนเงิน', 'Amount');
  String get categories_ => _t('หมวดหมู่', 'Category');
  String get manage => _t('จัดการ', 'Manage');
  String get addCategoryShort => _t('เพิ่มหมวด', 'Add');
  String get date => _t('วันที่', 'Date');
  String get note => _t('บันทึก', 'Note');
  String get noteHint => _t('เพิ่มโน้ต (ไม่บังคับ)', 'Add a note (optional)');

  String alertOver(String n, String a) =>
      _t('$nเกินงบแล้ว $a', '$n is over budget by $a');
  String alertNear(String n, int p) => _t('$nใช้ไปแล้ว $p%', '$n is $p% used');
  String get alertOverBody => _t(
    'ปรับวงเงิน หรือลดการใช้ในหมวดนี้',
    'Raise the limit or spend less in this category',
  );
  String leftForDays(String a, int d) =>
      _t('เหลือ $a อีก $d วัน', '$a left for ${d == 1 ? '1 day' : '$d days'}');
  String get back => _t('กลับ', 'Back');
  String get setBudget => _t('ตั้งงบ', 'Set budget');
  String get noBudgetsYet => _t('ยังไม่ได้ตั้งงบ', 'No budgets yet');
  String get noBudgetsBody => _t(
    'ตั้งวงเงินต่อเดือนให้แต่ละหมวด หรืองบรวมทั้งเดือน\nแอปจะนับจากรายจ่ายที่จดอยู่แล้วให้อัตโนมัติ',
    'Set a monthly limit per category, or one for the whole month.\nThe app counts the expenses you already log.',
  );
  String get setFirstBudget => _t('ตั้งงบแรก', 'Set your first budget');
  String get overBudget => _t('เกินงบแล้ว', 'Over budget');
  String get canStillSpend => _t('ใช้ได้อีก', 'Left to spend');
  String sumOfBudgets(String a) => _t('รวมงบทุกหมวด $a', 'All budgets $a');
  String ofBudget(String a) => _t('จากงบ $a', 'of $a');
  String usedPct(int p) => _t('ใช้ไป $p%', '$p% used');
  String aheadOfPace(int p) => _t(
    'ใช้เร็วกว่าแผน — ตอนนี้ควรใช้ไม่เกิน $p%',
    'Ahead of plan — aim for $p% or less by now',
  );
  String get perDay => _t('ใช้ได้ต่อวัน', 'Per day');
  String get monthEndForecast => _t('คาดปลายเดือน', 'Forecast');
  String get spentSoFar => _t('ใช้ไปแล้ว', 'Spent so far');
  String get adjust => _t('ปรับ', 'Adjust');
  String get budgetsByCategory => _t('งบตามหมวดหมู่', 'By category');
  String get sortedByUsed => _t('เรียงตาม % ใช้', 'Sorted by % used');
  String overBy(String a) => _t('เกิน $a', '$a over');
  String amountLeft(String a) => _t('เหลือ $a', '$a left');
  String unbudgetedSpent(String a) => _t(
    'หมวดที่ยังไม่ตั้งงบ ใช้ไป $a',
    'Categories without a budget: $a spent',
  );
  String get noCategoryBudgets =>
      _t('ยังไม่มีงบรายหมวด', 'No category budgets yet');
  String get enterLimitAboveZero =>
      _t('ใส่วงเงินมากกว่า 0', 'Enter an amount above 0');
  String deletedName(String n) => _t('ลบ$nแล้ว', 'Deleted $n');
  String get editBudget => _t('แก้ไขงบ', 'Edit budget');
  String get newBudget => _t('ตั้งงบใหม่', 'New budget');
  String get monthlyLimit => _t('วงเงินต่อเดือน', 'Monthly limit');
  String get budgetResetsHelp => _t(
    'งบเริ่มนับใหม่ทุกรอบเดือน ตามวันเริ่มรอบที่ตั้งไว้',
    'Budgets reset every cycle, on your cycle start day',
  );
  String get saveBudget => _t('บันทึกงบประมาณ', 'Save budget');
  String get deleteBudget => _t('ลบงบนี้', 'Delete this budget');
  String get totalBudget => _t('งบรวม', 'Overall budget');
  String budgetFor(String n) => _t('งบ$n', '$n budget');
  String get totalMonthBudget => _t('งบรวมทั้งเดือน', 'Whole-month budget');
  String get countsAllExpenses =>
      _t('นับรายจ่ายทุกหมวด', 'Counts all expenses');
  String get categoryBudget => _t('งบรายหมวด', 'Category budget');
  String get orPickTotal =>
      _t('หรือเลือก “งบรวมทั้งเดือน”', 'Or pick “Whole-month budget”');
  String get setBudgetFor => _t('ตั้งงบให้', 'Budget for');
  String avgSuggestion(String a) => _t(
    'เฉลี่ย 3 เดือนล่าสุด $a · แตะเพื่อใช้',
    'Last 3 months average $a · tap to use',
  );
  String get budgetNotFound => _t(
    'ไม่พบงบนี้ อาจถูกลบไปแล้ว',
    'Budget not found. It may have been deleted',
  );
  String outlookOver(String a) => _t(
    'เกินงบแล้ว $a ลองลดการใช้ในหมวดนี้จนจบรอบ',
    'Over budget by $a. Try to spend less here until the cycle ends',
  );
  String outlookRunsOut(String date, String a) => _t(
    'ด้วยความเร็วนี้ จะเกินงบวันที่ $date ลองใช้ไม่เกิน $a/วัน',
    'At this pace you\'ll go over on $date. Try to keep it under $a/day',
  );
  String outlookOnTrack(String a, int d) => _t(
    'อยู่ในแผน ใช้ได้อีกวันละ $a ($d วันที่เหลือ)',
    'On track. You can spend $a a day (${d == 1 ? '1 day' : '$d days'} left)',
  );
  String get cycleExpenses => _t('รายจ่ายรอบนี้', 'Expenses this cycle');
  String get txInCategory =>
      _t('รายการในหมวดนี้', 'Transactions in this category');
  String get noExpensesThisCycle =>
      _t('ยังไม่มีรายจ่ายในรอบนี้', 'No expenses this cycle yet');
  String get actionFailedNet => _t(
    'ทำรายการไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
    'That didn\'t work. Check your connection and try again',
  );
  String signOutDeviceQ(String n) => _t('ออกจากระบบ $n?', 'Sign out $n?');
  String get signOutDeviceBody => _t(
    'เครื่องนั้นจะส่งข้อมูลที่ค้างอยู่ขึ้นก่อน แล้วออกจากระบบและล้างข้อมูลในเครื่อง เมื่อเชื่อมต่ออินเทอร์เน็ตครั้งถัดไป',
    'Next time it goes online, that device will upload pending data, then sign out and clear its local data',
  );
  String signedOutDevice(String n) => _t('ออกจากระบบ $n แล้ว', 'Signed out $n');
  String get signOutOthersQ =>
      _t('ออกจากระบบอุปกรณ์อื่นทั้งหมด?', 'Sign out all other devices?');
  String signOutOthersBody(int n) => _t(
    'อุปกรณ์อื่น $n เครื่องจะออกจากระบบทันที ข้อมูลที่ยังไม่ได้ซิงก์ในเครื่องเหล่านั้นจะหายไป',
    '${n == 1 ? '1 other device' : '$n other devices'} will be signed out now. Unsynced data on them will be lost',
  );
  String get signOutAll => _t('ออกจากระบบทั้งหมด', 'Sign out all');
  String get signedOutOthers =>
      _t('ออกจากระบบอุปกรณ์อื่นแล้ว', 'Signed out other devices');
  String get signOutOthers =>
      _t('ออกจากระบบอุปกรณ์อื่นทั้งหมด', 'Sign out all other devices');
  String get unknownDeviceHelp => _t(
    'ไม่รู้จักอุปกรณ์ไหน ให้ออกจากระบบเครื่องนั้นได้ทันที',
    'Don\'t recognize a device? Sign it out right away',
  );
  String get thisDeviceShort => _t('เครื่องนี้', 'This device');
  String get devicesLoadFailed => _t(
    'โหลดรายการอุปกรณ์ไม่ได้\nตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
    'Couldn\'t load devices\nCheck your connection and try again',
  );
  String get enterCategoryName =>
      _t('ใส่ชื่อหมวดหมู่', 'Enter a category name');
  String get categoryNameTaken =>
      _t('มีหมวดชื่อนี้อยู่แล้ว', 'A category with this name already exists');
  String deleteCategoryQ(String n) =>
      _t('ลบหมวด "$n"?', 'Delete category "$n"?');
  String get deleteCategoryKeepsTx => _t(
    'รายการเดิมในหมวดนี้ยังอยู่ แต่จะเลือกหมวดนี้ไม่ได้อีก',
    'Existing transactions stay, but you won\'t be able to pick this category again',
  );
  String categoryDeleted(String n) => _t('ลบหมวด $n แล้ว', 'Deleted $n');
  String get editCategory => _t('แก้ไขหมวดหมู่', 'Edit category');
  String get newCategory => _t('หมวดหมู่ใหม่', 'New category');
  String get categoryHint => _t('เช่น ค่าเลี้ยงแมว', 'e.g. Cat food');
  String get createCategory => _t('สร้างหมวดหมู่', 'Create category');
  String get deleteCategory => _t('ลบหมวดหมู่', 'Delete category');

  String get saveFailed =>
      _t('บันทึกไม่สำเร็จ ลองอีกครั้ง', 'Couldn\'t save. Try again');
  String get welcome => _t('ยินดีต้อนรับ', 'Welcome');
  String welcomeName(String n) => _t('ยินดีต้อนรับ, $n', 'Welcome, $n');
  String get setupIntro => _t(
    'ตั้งค่าเล็กน้อยก่อนเริ่มใช้งาน แก้ไขภายหลังได้ในหน้าบัญชี',
    'A few settings before you start. You can change them later in My account',
  );
  String dayOfEachMonth(int d) =>
      _t('วันที่ $d ของเดือน', 'Day $d of the month');
  String get getStarted => _t('เริ่มใช้งาน', 'Get started');
  String get skipForNow => _t('ข้ามไปก่อน', 'Skip for now');
  String foundOnDevice(int n) =>
      _t('พบ $n รายการในเครื่องนี้', '$n ${_items(n)} found on this device');
  String get guestDataMoves => _t(
    'รายการที่จดไว้ก่อนล็อกอินจะถูกย้ายเข้าบัญชีของคุณ',
    'Transactions logged before sign-in will move into your account',
  );
  String get guestDataStays => _t(
    'รายการที่จดไว้ก่อนล็อกอินจะอยู่ในเครื่องนี้เท่านั้น',
    'Transactions logged before sign-in will stay on this device only',
  );
  String get signInUnavailableGuest => _t(
    'ยังเข้าสู่ระบบไม่ได้ในเวอร์ชันนี้ ใช้งานแบบไม่ล็อกอินไปก่อนได้',
    'Sign-in isn\'t available in this version. You can use the app without signing in for now',
  );
  String get useAsGuest => _t(
    'ใช้งานแบบไม่ล็อกอิน (เก็บข้อมูลในเครื่อง)',
    'Use without signing in (data stays on device)',
  );
  String get byUsingYouAccept =>
      _t('การใช้งานถือว่ายอมรับ', 'By using the app you accept the');
  String get privacyPolicy => _t('นโยบายความเป็นส่วนตัว', 'Privacy Policy');
  String get welcomeTitle =>
      _t('เงินของคุณ\nชัดเจนในทุกบาท', 'Know where\nevery baht goes');
  String get welcomeBody => _t(
    'จดรายรับรายจ่ายง่ายๆ ดูสรุปรายเดือน และซิงก์ข้อมูลทุกอุปกรณ์ด้วยบัญชี Apple หรือ Google',
    'Log income and expenses easily, see monthly summaries, and sync across devices with Apple or Google',
  );
  String get featBackup => _t(
    'สำรองข้อมูลอัตโนมัติ ไม่หายแม้เปลี่ยนเครื่อง',
    'Automatic backup, even when you switch phones',
  );
  String get featNoPassword => _t(
    'ไม่ต้องจำรหัสผ่าน ใช้ Apple หรือ Google',
    'No password to remember. Use Apple or Google',
  );
  String get featMultiDevice =>
      _t('ใช้ได้หลายอุปกรณ์พร้อมกัน', 'Use on several devices at once');
  String get periodWeek => _t('สัปดาห์', 'Week');
  String get periodMonth => _t('เดือน', 'Month');
  String get periodYear => _t('ปี', 'Year');
  String get saved => _t('ออมได้', 'Saved');
  String get expenseByCategory =>
      _t('รายจ่ายตามหมวดหมู่', 'Expenses by category');
  String get total => _t('รวม', 'Total');
  String get noExpensesInPeriod =>
      _t('ยังไม่มีรายจ่ายในช่วงนี้', 'No expenses in this period yet');
  String lastNPeriods(int n, ReportKind k) => isEn
      ? 'Last $n ${switch (k) {
          ReportKind.week => 'weeks',
          ReportKind.month => 'months',
          ReportKind.year => 'years',
        }}'
      : '$n ${switch (k) {
          ReportKind.week => 'สัปดาห์',
          ReportKind.month => 'เดือน',
          ReportKind.year => 'ปี',
        }}ล่าสุด';
  String get inShort => _t('รับ', 'In');
  String get outShort => _t('จ่าย', 'Out');
  String get prevMonth => _t('เดือนก่อน', 'Previous month');
  String get nextMonth => _t('เดือนถัดไป', 'Next month');
  String get all => _t('ทั้งหมด', 'All');
  String txCount(int n) =>
      _t('$n รายการ', n == 1 ? '1 transaction' : '$n transactions');
  String inAmount(String a) => _t('รับ $a', 'In $a');
  String outAmount(String a) => _t('จ่าย $a', 'Out $a');
  String get noTxThisMonth =>
      _t('ไม่มีรายการในเดือนนี้', 'No transactions this month');
  String get addCategory => _t('เพิ่มหมวดหมู่', 'Add category');
  String get noCategories => _t(
    'ยังไม่มีหมวดหมู่ — แตะ + เพื่อเพิ่ม',
    'No categories yet — tap + to add one',
  );
  String get reorderCategoriesHelp => _t(
    'ลากที่ ⋮⋮ เพื่อเรียงลำดับ ลำดับนี้ใช้ในหน้าเพิ่มรายการ',
    'Drag ⋮⋮ to reorder. This order is used when adding transactions',
  );
  String dragToReorder(String n) =>
      _t('ลากเพื่อเรียง $n', 'Drag to reorder $n');
  String get totalAllAccounts => _t('ยอดรวมทุกบัญชี', 'Total across accounts');
  String get afterCardDebt =>
      _t('หักยอดค้างบัตรเครดิตแล้ว', 'After credit card balances');
  String get reorderAccountsHelp => _t(
    'ลากที่ ⋮⋮ เพื่อเรียงลำดับ ลำดับนี้ใช้ตอนเลือกบัญชี',
    'Drag ⋮⋮ to reorder. This order is used when picking an account',
  );
  String get cashAndWallets => _t('เงินสด & กระเป๋าเงิน', 'Cash & wallets');
  String get payFromWhich => _t('จ่ายจากบัญชีไหน', 'Pay from which account?');
  String get receiveIntoWhich =>
      _t('รับเข้าบัญชีไหน', 'Receive into which account?');
  String get addAccountCardWallet =>
      _t('เพิ่มบัญชี / บัตร / e-Wallet', 'Add account / card / e-Wallet');

  String get today => _t('วันนี้', 'Today');
  String get yesterday => _t('เมื่อวาน', 'Yesterday');
  String get activeNow => _t('ใช้งานอยู่', 'Active now');

  // @@STRINGS@@
}
