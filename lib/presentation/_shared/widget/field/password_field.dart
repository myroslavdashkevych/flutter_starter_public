import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A password field with a button that shows or hides the password (AUTH-16).
/// Whether it is shown is this widget's own state (doc/spec/architecture.md,
/// State management).
class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    required this.label,
    required this.enabled,
    required this.autofillHint,
    required this.textInputAction,
    this.onSubmitted,
    this.errorText,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;

  /// [AutofillHints.password] or [AutofillHints.newPassword] (AUTH-15).
  final String autofillHint;

  /// [TextInputAction.next], or [TextInputAction.done] in the last field of
  /// a form, which passes [onSubmitted] (AUTH-4).
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final String? errorText;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _isVisible = false;

  // "Next" on the keyboard skips the button and reaches the next field.
  final _buttonFocusNode = FocusNode(skipTraversal: true);

  @override
  void dispose() {
    _buttonFocusNode.dispose();
    super.dispose();
  }

  void _handleVisibilityTap() => setState(() => _isVisible = !_isVisible);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: !_isVisible,
      // iOS gets a Latin-only keyboard without emoji in both states
      // (AUTH-16.5): it applies a new keyboard type only when the field gains
      // focus, so the type must not change on a tap of the toggle. Android
      // keeps text: a hidden visiblePassword would override the password
      // variation that obscureText sets.
      keyboardType: Theme.of(context).platform == TargetPlatform.iOS
          ? TextInputType.visiblePassword
          : TextInputType.text,
      autocorrect: false,
      enableSuggestions: false,
      // Flutter turns these on for a shown password; the keyboard must keep it
      // as typed and out of its history in both states (AUTH-16).
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      enableIMEPersonalizedLearning: false,
      textInputAction: widget.textInputAction,
      onSubmitted: (_) => widget.onSubmitted?.call(),
      autofillHints: [widget.autofillHint],
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: widget.errorText,
        suffixIcon: IconButton(
          focusNode: _buttonFocusNode,
          onPressed: widget.enabled ? _handleVisibilityTap : null,
          // The tooltip is the screen reader label (ACC-1).
          tooltip: _isVisible ? l10n.authHidePassword : l10n.authShowPassword,
          icon: Icon(
            _isVisible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
    );
  }
}
