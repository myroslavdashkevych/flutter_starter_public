import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/_shared/theme/build_context_page_padding.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/dialog/confirm_dialog.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/message_view.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_bloc.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_event.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_state.dart';
import 'package:flutter_starter/presentation/profile/widget/delete_account_dialog.dart';
import 'package:material_ui/material_ui.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    required this.providerMethods,
    required this.onSignIn,
    required this.onFavorites,
    required this.onSignInMethods,
    super.key,
  });

  /// The Google and Apple methods the sign-in page offers (AUTH-9); they
  /// decide how account deletion checks the user (PRF-5).
  final Set<SignInMethod> providerMethods;
  final VoidCallback onSignIn;
  final VoidCallback onFavorites;
  final VoidCallback onSignInMethods;

  Future<void> _handleSignOutTap(BuildContext context) async {
    final l10n = context.l10n;
    final bloc = context.read<ProfileBloc>();
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.profileSignOutTitle,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.profileSignOut,
      isDestructive: true,
    );
    if (confirmed) bloc.add(const ProfileSignOutRequested());
  }

  Future<void> _handleDeleteAccountTap(BuildContext context) =>
      showDialog<void>(
        context: context,
        builder: (_) => BlocProvider.value(
          value: context.read<ProfileBloc>(),
          child: DeleteAccountDialog(offeredProviders: providerMethods),
        ),
      );

  /// The snackbar text of the last **Send again** or **I have verified**.
  String? _verificationText(ProfileState state, AppLocalizations l10n) =>
      switch (state.verificationMessage) {
        ProfileVerificationMessage.sent => l10n.profileEmailVerificationSent,
        ProfileVerificationMessage.notVerifiedYet =>
          l10n.profileEmailNotVerifiedYet,
        null => state.verificationFailure?.message(l10n),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: MultiBlocListener(
        listeners: [
          BlocListener<ProfileBloc, ProfileState>(
            listenWhen: (previous, current) =>
                previous.signOutFailure != current.signOutFailure &&
                current.signOutFailure != null,
            listener: (context, state) =>
                ScaffoldMessenger.of(context)
                    .showMessage(state.signOutFailure!.message(l10n)),
          ),
          // The Bloc clears the outcome when an action starts, so a repeated
          // outcome shows again (PRF-12, PRF-13).
          BlocListener<ProfileBloc, ProfileState>(
            listenWhen: (previous, current) =>
                _verificationText(current, l10n) != null &&
                _verificationText(previous, l10n) !=
                    _verificationText(current, l10n),
            listener: (context, state) =>
                ScaffoldMessenger.of(context)
                    .showMessage(_verificationText(state, l10n)!),
          ),
        ],
        child: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            if (!state.isAuthKnown) return const SizedBox.shrink();
            final user = state.user;
            if (user == null) {
              return MessageView(
                text: l10n.profileGuestMessage,
                action: FilledButton(
                  onPressed: onSignIn,
                  child: Text(l10n.profileSignIn),
                ),
              );
            }
            return ListView(
              padding: context.pagePadding(),
              children: [
                if (user.signInMethods.contains(SignInMethod.password) &&
                    !user.isEmailVerified)
                  const _EmailVerificationNotice(),
                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: Text(l10n.authEmailLabel),
                  subtitle: Text(user.email ?? ''),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.favorite_border),
                  title: Text(l10n.favoriteListTitle),
                  onTap: onFavorites,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: Text(l10n.profileSignInMethods),
                  onTap: onSignInMethods,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_outlined),
                  title: Text(l10n.profileSignOut),
                  onTap: () => _handleSignOutTap(context),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: Text(l10n.profileDeleteAccount),
                  onTap: () => _handleDeleteAccountTap(context),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EmailVerificationNotice extends StatelessWidget {
  const _EmailVerificationNotice();

  void _handleSendAgainTap(BuildContext context) =>
      context.read<ProfileBloc>().add(
        ProfileVerificationEmailRequested(
          languageCode: Localizations.localeOf(context).languageCode,
        ),
      );

  void _handleCheckTap(BuildContext context) => context.read<ProfileBloc>().add(
    const ProfileVerificationCheckRequested(),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      margin: const EdgeInsets.all(AppSpacing.content),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.content),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.item,
          children: [
            Text(l10n.profileEmailNotVerified),
            Wrap(
              spacing: AppSpacing.item,
              children: [
                TextButton(
                  onPressed: () => _handleSendAgainTap(context),
                  child: Text(l10n.profileEmailVerificationSend),
                ),
                TextButton(
                  onPressed: () => _handleCheckTap(context),
                  child: Text(l10n.profileEmailVerificationCheck),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
