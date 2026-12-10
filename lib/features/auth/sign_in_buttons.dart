import 'package:flutter/material.dart';

import '../../ui/tokens.dart';
import '../../ui/theme.dart';
import '../../l10n/strings.dart';

/// Sign in with Apple, styled per Apple's guidelines: black, the Apple
/// logo, and at least as prominent as the Google button next to it.
class AppleSignInButton extends StatelessWidget {
  const AppleSignInButton({
    super.key,
    required this.busy,
    required this.onPressed,
  });

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // Apple's guidelines: black button on light, white on dark.
    final (bg, fg) = AppColors.isDark
        ? (Colors.white, Colors.black)
        : (Colors.black, Colors.white);
    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          disabledBackgroundColor: bg,
          foregroundColor: fg,
          disabledForegroundColor: fg,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: appFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.apple, size: 22),
            SizedBox(width: 8),
            Flexible(
              child: Text(tr.continueApple, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.busy,
    required this.onPressed,
  });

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
          side: BorderSide(color: AppColors.line),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: appFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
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
              child: Text(tr.continueGoogle, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
