import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/tokens.dart';
import 'auth_service.dart';
import 'sign_in_buttons.dart';

/// Design frame: A1 ยินดีต้อนรับ / เข้าสู่ระบบ. Shown on first launch until
/// the user picks Google or guest; the router then leaves this screen.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(AuthActions) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(authActionsProvider));
    } on AuthNotConfigured {
      _toast('ยังเข้าสู่ระบบไม่ได้ในเวอร์ชันนี้ ใช้งานแบบไม่ล็อกอินไปก่อนได้');
    } catch (_) {
      _toast('เข้าสู่ระบบไม่สำเร็จ ลองอีกครั้ง');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Hero(),
                    const Spacer(),
                    const SizedBox(height: 24),
                    AppleSignInButton(
                      busy: _busy,
                      onPressed: () => _run((a) => a.signInWithApple()),
                    ),
                    const SizedBox(height: 12),
                    GoogleSignInButton(
                      busy: _busy,
                      onPressed: () => _run((a) => a.signInWithGoogle()),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _run((a) => a.continueAsGuest()),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text(
                        'ใช้งานแบบไม่ล็อกอิน (เก็บข้อมูลในเครื่อง)',
                      ),
                    ),
                    const SizedBox(height: 4),
                    const _PrivacyNote(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The privacy policy hosted on GitHub Pages (docs/privacy.html), the same
/// URL App Store Connect lists.
final _privacyPolicyUrl = Uri.parse(
  'https://thadchet.github.io/financial-app-client/privacy.html',
);

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5);
    return Column(
      children: [
        const Text('การใช้งานถือว่ายอมรับ', style: style),
        Semantics(
          link: true,
          child: InkWell(
            onTap: () =>
                launchUrl(_privacyPolicyUrl, mode: LaunchMode.inAppBrowserView),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                'นโยบายความเป็นส่วนตัว',
                style: style.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.accent,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              LucideIcons.wallet,
              size: 30,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'เงินของคุณ\nชัดเจนในทุกบาท',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'จดรายรับรายจ่ายง่ายๆ ดูสรุปรายเดือน และซิงก์ข้อมูลทุกอุปกรณ์ด้วยบัญชี Apple หรือ Google',
            style: TextStyle(fontSize: 15, color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 28),
          for (final (icon, text) in const [
            (LucideIcons.cloud, 'สำรองข้อมูลอัตโนมัติ ไม่หายแม้เปลี่ยนเครื่อง'),
            (
              LucideIcons.shieldCheck,
              'ไม่ต้องจำรหัสผ่าน ปลอดภัยด้วย Apple หรือ Google',
            ),
            (LucideIcons.smartphone, 'ใช้ได้หลายอุปกรณ์พร้อมกัน'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 16, color: AppColors.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
