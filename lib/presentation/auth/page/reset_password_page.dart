import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/auth/bloc/reset_password_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/reset_password_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/reset_password_state.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_form_layout.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_starter/presentation/auth/widget/email_field.dart';
import 'package:material_ui/material_ui.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({required this.onSignIn, super.key});

  final VoidCallback onSignIn;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _handleSubmit() => context.read<ResetPasswordBloc>().add(
    ResetPasswordSubmitted(
      email: _email.text.trim(),
      languageCode: Localizations.localeOf(context).languageCode,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<ResetPasswordBloc, ResetPasswordState>(
      builder: (context, state) {
        final isIdle = !state.isSubmitting;
        return AuthFormLayout(
          title: l10n.resetPasswordTitle,
          isBusy: state.isSubmitting,
          children: [
            if (state.isSent)
              Text(l10n.resetPasswordSent, textAlign: TextAlign.center)
            else ...[
              EmailField(
                controller: _email,
                enabled: isIdle,
                textInputAction: TextInputAction.done,
                onSubmitted: _handleSubmit,
                error: state.emailError,
              ),
              if (state.failure case final failure?)
                FailureText(failure: failure),
              AuthSubmitButton(
                label: l10n.resetPasswordSubmit,
                onPressed: isIdle ? _handleSubmit : null,
              ),
            ],
            TextButton(
              onPressed: isIdle ? widget.onSignIn : null,
              child: Text(l10n.resetPasswordBackToSignIn),
            ),
          ],
        );
      },
    );
  }
}
