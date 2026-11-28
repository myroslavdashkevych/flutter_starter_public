import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_field_error_message.dart';
import 'package:material_ui/material_ui.dart';

class EmailField extends StatelessWidget {
  const EmailField({
    required this.controller,
    required this.enabled,
    required this.textInputAction,
    this.onSubmitted,
    this.error,
    this.label,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;

  /// [TextInputAction.next], or [TextInputAction.done] in the last field of
  /// a form, which passes [onSubmitted] (AUTH-4).
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final AuthFieldError? error;

  /// "Email" when null.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      textInputAction: textInputAction,
      onSubmitted: (_) => onSubmitted?.call(),
      autofillHints: const [AutofillHints.email],
      decoration: InputDecoration(
        labelText: label ?? l10n.authEmailLabel,
        errorText: error?.message(l10n),
      ),
    );
  }
}
