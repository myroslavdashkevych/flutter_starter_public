import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_outcome.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_state.dart';
import 'package:flutter_starter/presentation/auth/widget/sign_in_method_dialog.dart';
import 'package:flutter_starter/presentation/auth/widget/sign_in_method_label.dart';
import 'package:material_ui/material_ui.dart';

/// The account's email and sign-in methods with **Link**, **Add**,
/// **Unlink**, **Change email** and **Change password** (SCR-11, PRF-15,
/// PRF-20).
class SignInMethodPage extends StatelessWidget {
  const SignInMethodPage({required this.providerMethods, super.key});

  /// The Google and Apple methods the sign-in page offers (AUTH-9); the route
  /// builder decides from the flavor config and the platform.
  final Set<SignInMethod> providerMethods;

  void _handleOutcome(BuildContext context, SignInMethodState state) {
    final l10n = context.l10n;
    final text = switch (state.outcome) {
      SignInMethodOutcome.passwordChanged => l10n.signInMethodPasswordChanged,
      SignInMethodOutcome.emailChangeRequested =>
        l10n.signInMethodEmailChangeRequested,
      null => null,
    };
    if (text == null) return;
    ScaffoldMessenger.of(context).showMessage(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.signInMethodTitle)),
      body: BlocConsumer<SignInMethodBloc, SignInMethodState>(
        listenWhen: (previous, current) =>
            previous.outcome != current.outcome && current.outcome != null,
        listener: _handleOutcome,
        builder: (context, state) {
          // Empty until the user is known, and if the session ends while the
          // page is open: Profile shows the guest view.
          final user = state.user;
          if (user == null) return const SizedBox.shrink();
          final hasPassword = user.signInMethods.contains(
            SignInMethod.password,
          );
          // A row and the change row below it form one group; dividers
          // separate the groups.
          final groups = [
            if (user.email case final email?) ...[
              [
                _EmailTile(email: email),
                if (hasPassword)
                  _ChangeTile(
                    action: SignInMethodDialogAction.changeEmail,
                    user: user,
                  ),
              ],
              [
                _MethodTile(
                  method: SignInMethod.password,
                  user: user,
                  offeredProviders: providerMethods,
                ),
                if (hasPassword)
                  _ChangeTile(
                    action: SignInMethodDialogAction.changePassword,
                    user: user,
                  ),
              ],
            ],
            // Apple first, as on the sign-in page (AUTH-9).
            for (final method in [SignInMethod.apple, SignInMethod.google])
              if (providerMethods.contains(method))
                [
                  _MethodTile(
                    method: method,
                    user: user,
                    offeredProviders: providerMethods,
                  ),
                ],
          ];
          return ListView(
            padding: context.pagePadding(),
            children: [
              for (final (index, group) in groups.indexed) ...[
                if (index > 0) const Divider(),
                ...group,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Opens the dialog of [action] over the page's Bloc, after clearing the
/// outcome of an earlier dialog.
Future<void> _showActionDialog(
  BuildContext context, {
  required SignInMethodDialogAction action,
  required SignInMethod method,
  required User user,
  required Set<SignInMethod> offeredProviders,
}) {
  final bloc = context.read<SignInMethodBloc>()
    ..add(const SignInMethodDialogOpened());
  return showDialog<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: SignInMethodDialog(
        action: action,
        method: method,
        user: user,
        offeredProviders: offeredProviders,
      ),
    ),
  );
}

/// The account's email, which changes only when the link of an email change
/// is opened (PRF-20, PRF-22).
class _EmailTile extends StatelessWidget {
  const _EmailTile({required this._email});

  final String _email;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.email_outlined),
    title: Text(_email),
    subtitle: Text(context.l10n.authEmailLabel),
  );
}

/// **Change email** below the email or **Change password** below the password
/// row, for an account with a password (PRF-20). A row of its own, not a
/// button in the row above: next to a long email or at 200% text the button
/// would leave the row no room (ACC-4).
class _ChangeTile extends StatelessWidget {
  const _ChangeTile({required this._action, required this._user});

  /// [SignInMethodDialogAction.changeEmail] or
  /// [SignInMethodDialogAction.changePassword].
  final SignInMethodDialogAction _action;
  final User _user;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEmail = _action == SignInMethodDialogAction.changeEmail;
    final isBusy = context.select((SignInMethodBloc bloc) => bloc.state.isBusy);
    return ListTile(
      leading: Icon(isEmail ? Icons.edit_outlined : Icons.lock_reset_outlined),
      title: Text(
        isEmail
            ? l10n.signInMethodChangeEmail
            : l10n.signInMethodChangePassword,
      ),
      enabled: !isBusy,
      onTap: () => _showActionDialog(
        context,
        action: _action,
        method: SignInMethod.password,
        user: _user,
        // The check is always the password (PRF-21, PRF-22), so no provider
        // is needed.
        offeredProviders: const {},
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this._method,
    required this._user,
    required this._offeredProviders,
  });

  final SignInMethod _method;
  final User _user;
  final Set<SignInMethod> _offeredProviders;

  Future<void> _handleActionTap(
    BuildContext context,
    SignInMethodDialogAction action,
  ) => _showActionDialog(
    context,
    action: action,
    method: _method,
    user: _user,
    offeredProviders: _offeredProviders,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLinked = _user.signInMethods.contains(_method);
    final action = switch ((isLinked, _method)) {
      // The last method is never removed (PRF-15).
      (true, _) when _user.signInMethods.length < 2 => null,
      (true, _) => SignInMethodDialogAction.unlink,
      (false, SignInMethod.password) => SignInMethodDialogAction.addPassword,
      (false, _) => SignInMethodDialogAction.link,
    };
    final isBusy = context.select((SignInMethodBloc bloc) => bloc.state.isBusy);
    return ListTile(
      leading: Icon(switch (_method) {
        SignInMethod.password => Icons.password_outlined,
        SignInMethod.google ||
        SignInMethod.apple => Icons.account_circle_outlined,
      }),
      title: Text(_method.label(l10n)),
      subtitle: Text(
        isLinked ? l10n.signInMethodLinked : l10n.signInMethodNotLinked,
      ),
      trailing: action == null
          ? null
          : TextButton(
              onPressed: isBusy
                  ? null
                  : () => _handleActionTap(context, action),
              child: Text(switch (action) {
                SignInMethodDialogAction.link => l10n.signInMethodLink,
                SignInMethodDialogAction.addPassword => l10n.signInMethodAdd,
                SignInMethodDialogAction.unlink => l10n.signInMethodUnlink,
                // Offered by their own tiles, never by a method row.
                SignInMethodDialogAction.changePassword ||
                SignInMethodDialogAction.changeEmail => '',
              }),
            ),
    );
  }
}
