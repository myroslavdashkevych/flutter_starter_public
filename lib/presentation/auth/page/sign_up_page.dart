import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_state.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_field_error_message.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_form_layout.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_starter/presentation/auth/widget/email_field.dart';
import 'package:material_ui/material_ui.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({
    required this.onSignIn,
    required this.onSuccess,
    super.key,
  });

  final VoidCallback onSignIn;
  final VoidCallback onSuccess;

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _handleSubmit() => context.read<SignUpBloc>().add(
    SignUpSubmitted(
      email: _email.text.trim(),
      password: _password.text,
      confirmation: _confirmation.text,
      languageCode: Localizations.localeOf(context).languageCode,
    ),
  );

  void _handleSuccess() {
    // Asks the platform to save the new credentials (AUTH-15).
    TextInput.finishAutofillContext();
    widget.onSuccess();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<SignUpBloc, SignUpState>(
      listenWhen: (previous, current) =>
          !previous.isSuccess && current.isSuccess,
      listener: (_, _) => _handleSuccess(),
      builder: (context, state) {
        final isIdle = !state.isSubmitting;
        return AuthFormLayout(
          title: l10n.signUpTitle,
          isBusy: state.isSubmitting,
          children: [
            EmailField(
              controller: _email,
              enabled: isIdle,
              textInputAction: TextInputAction.next,
              error: state.emailError,
            ),
            PasswordField(
              controller: _password,
              label: l10n.authPasswordLabel,
              enabled: isIdle,
              autofillHint: AutofillHints.newPassword,
              textInputAction: TextInputAction.next,
              errorText: state.passwordError?.message(l10n),
            ),
            PasswordField(
              controller: _confirmation,
              label: l10n.authConfirmPasswordLabel,
              enabled: isIdle,
              autofillHint: AutofillHints.newPassword,
              textInputAction: TextInputAction.done,
              onSubmitted: _handleSubmit,
              errorText: state.confirmationError?.message(l10n),
            ),
            if (state.failure case final failure?)
              FailureText(failure: failure),
            AuthSubmitButton(
              label: l10n.signUpSubmit,
              onPressed: isIdle ? _handleSubmit : null,
            ),
            TextButton(
              onPressed: isIdle ? widget.onSignIn : null,
              child: Text(l10n.signUpHaveAccount),
            ),
          ],
        );
      },
    );
  }
}
