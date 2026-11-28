import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/app_color_extension.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_size.dart';
import 'package:material_ui/material_ui.dart';

/// "Continue with Google", built to Google's sign-in branding guidelines
/// (doc/spec/implementation/auth.md, Sign-in buttons). Disabled when
/// [onPressed] is null.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.appColor;
    final padding = theme.platform == TargetPlatform.iOS
        ? AppSize.googleButtonIosPadding
        : AppSize.googleButtonAndroidPadding;
    // Disabled, the whole button, "G" included, takes the theme's disabled
    // opacity, as the Apple button does, so both look the same (AUTH-4).
    return Opacity(
      opacity: onPressed == null ? theme.disabledColor.a : 1,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.googleButton,
          foregroundColor: colors.onGoogleButton,
          disabledBackgroundColor: colors.googleButton,
          disabledForegroundColor: colors.onGoogleButton,
          side: BorderSide(color: colors.googleButtonOutline),
          minimumSize: const Size.fromHeight(AppSize.signInButtonHeight),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: EdgeInsetsDirectional.only(
            start: padding.start,
            end: padding.end,
          ),
          textStyle: theme.textTheme.labelLarge,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: padding.gap,
          children: [
            Image.asset(
              'assets/image/auth/google_logo.png',
              width: AppSize.googleLogo,
              height: AppSize.googleLogo,
              excludeFromSemantics: true,
            ),
            Flexible(child: Text(context.l10n.signInContinueWithGoogle)),
          ],
        ),
      ),
    );
  }
}
