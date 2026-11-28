import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_state.dart';
import 'package:flutter_starter/presentation/auth/widget/apple_sign_in_button.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_field_error_message.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_form_layout.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_submit_button.dart';
import 'package:flutter_starter/presentation/auth/widget/email_field.dart';
import 'package:flutter_starter/presentation/auth/widget/google_sign_in_button.dart';
import 'package:flutter_starter/presentation/auth/widget/sign_in_method_label.dart';
import 'package:material_ui/material_ui.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({
    required this.providerMethods,
    required this.onSignUp,
    required this.onResetPassword,
    required this.onSuccess,
    super.key,
  });

  /// The Google and Apple buttons to show (AUTH-9); the route builder decides
  /// from the flavor config and the platform.
  final Set<SignInMethod> providerMethods;
  final VoidCallback onSignUp;
  final VoidCallback onResetPassword;
  final VoidCallback onSuccess;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _handleSubmit() => context.read<SignInBloc>().add(
    SignInSubmitted(email: _email.text.trim(), password: _password.text),
  );

  void _handleSuccess(SignInState state) {
    // Only the email form holds credentials to save (AUTH-15).
    if (state.signedInWith == SignInMethod.password) {
      TextInput.finishAutofillContext();
    }
    if ((state.pendingLink, state.linkOutcome) case (
      final method?,
      final outcome?,
    )) {
      _showLinkOutcome(method, outcome);
    }
    widget.onSuccess();
  }

  /// Shown by the app's messenger, so it stays visible on the page the user
  /// lands on (AUTH-17, AUTH-18).
  void _showLinkOutcome(SignInMethod method, SignInLinkOutcome outcome) {
    final l10n = context.l10n;
    final provider = method.label(l10n);
    ScaffoldMessenger.of(context).showMessage(switch (outcome) {
      SignInLinkOutcome.linked => l10n.signInLinked(provider),
      SignInLinkOutcome.notLinked => l10n.signInNotLinked(provider),
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<SignInBloc, SignInState>(
      listenWhen: (previous, current) =>
          previous.signedInWith == null && current.signedInWith != null,
      listener: (_, state) => _handleSuccess(state),
      builder: (context, state) {
        final isIdle = !state.isSubmitting;
        return AuthFormLayout(
          title: l10n.signInTitle,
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
              autofillHint: AutofillHints.password,
              textInputAction: TextInputAction.done,
              onSubmitted: _handleSubmit,
              errorText: state.passwordError?.message(l10n),
            ),
            if (state.pendingLink case final method?)
              Text(l10n.signInPendingLink(method.label(l10n))),
            if (state.failure case final failure?)
              FailureText(failure: failure),
            AuthSubmitButton(
              label: l10n.signInSubmit,
              onPressed: isIdle ? _handleSubmit : null,
            ),
            // Apple first: both rule sets ask for equal prominence (AUTH-9).
            if (widget.providerMethods.contains(SignInMethod.apple))
              AppleSignInButton(
                onPressed: isIdle
                    ? () => context.read<SignInBloc>().add(
                        const SignInWithAppleRequested(),
                      )
                    : null,
              ),
            if (widget.providerMethods.contains(SignInMethod.google))
              GoogleSignInButton(
                onPressed: isIdle
                    ? () => context.read<SignInBloc>().add(
                        const SignInWithGoogleRequested(),
                      )
                    : null,
              ),
            TextButton(
              onPressed: isIdle ? widget.onResetPassword : null,
              child: Text(l10n.signInForgotPassword),
            ),
            TextButton(
              onPressed: isIdle ? widget.onSignUp : null,
              child: Text(l10n.signInCreateAccount),
            ),
          ],
        );
      },
    );
  }
}
