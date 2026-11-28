import 'package:flutter/services.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_size.dart';
import 'package:material_ui/material_ui.dart';

/// "Continue with Apple": Apple's system button (`ASAuthorizationAppleIDButton`)
/// in an iOS platform view, so Apple draws and localizes it and the app ships
/// no Apple artwork (doc/spec/implementation/auth.md, Sign-in buttons). The
/// native button takes no touches: this widget handles the tap and the screen
/// reader label. iOS only. Disabled when [onPressed] is null.
class AppleSignInButton extends StatelessWidget {
  const AppleSignInButton({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  /// Registered by `AppleSignInButtonFactory` in `ios/Runner/AppDelegate.swift`.
  static const _viewType = 'flutter_starter/apple_sign_in_button';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: context.l10n.signInContinueWithApple,
      excludeSemantics: true,
      child: SizedBox(
        height: AppSize.signInButtonTapTarget,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: SizedBox(
                height: AppSize.signInButtonHeight,
                width: double.infinity,
                child: Opacity(
                  // The theme's disabled opacity, as on the whole Google
                  // button.
                  opacity: onPressed == null ? theme.disabledColor.a : 1,
                  child: UiKitView(
                    viewType: _viewType,
                    creationParams: {
                      // White on a dark background, white with an outline on
                      // a light one (Apple HIG, Sign in with Apple).
                      'style': switch (theme.brightness) {
                        Brightness.dark => 'white',
                        Brightness.light => 'whiteOutline',
                      },
                      // A stadium, like the app's other buttons (Apple allows
                      // any radius).
                      'cornerRadius': AppSize.signInButtonHeight / 2,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                  ),
                ),
              ),
            ),
            // Above the native view, so the ripple is visible and the tap
            // reaches Flutter.
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                customBorder: const StadiumBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
