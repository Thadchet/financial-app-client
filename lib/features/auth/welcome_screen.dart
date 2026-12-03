import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../ui/tokens.dart';
import 'auth_service.dart';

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
      _toast(
        'ยังเข้าสู่ระบบด้วย Google ไม่ได้ในเวอร์ชันนี้ ใช้งานแบบไม่ล็อกอินไปก่อนได้',
      );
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
                    _GoogleButton(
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
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text(
                        'ใช้งานแบบไม่ล็อกอิน (เก็บข้อมูลในเครื่อง)',
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'การเข้าสู่ระบบถือว่ายอมรับข้อกำหนดการใช้งาน\nและนโยบายความเป็นส่วนตัว',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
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
            'จดรายรับรายจ่ายง่ายๆ ดูสรุปรายเดือน และซิงก์ข้อมูลทุกอุปกรณ์ด้วยบัญชี Google',
            style: TextStyle(fontSize: 15, color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 28),
          for (final (icon, text) in const [
            (LucideIcons.cloud, 'สำรองข้อมูลอัตโนมัติ ไม่หายแม้เปลี่ยนเครื่อง'),
            (LucideIcons.shieldCheck, 'ไม่ต้องจำรหัสผ่าน ปลอดภัยด้วย Google'),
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
                        fontSize: 14,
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

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          disabledBackgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.line),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent,
                ),
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Center(
                      child: Text(
                        'G',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4285F4),
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'ดำเนินการต่อด้วย Google',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
