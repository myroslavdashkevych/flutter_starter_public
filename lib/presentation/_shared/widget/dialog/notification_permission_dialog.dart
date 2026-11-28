import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/widget/dialog/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before the system request, which iOS shows only once. Returns whether
/// the user agreed, or null when [context] is gone and nothing was shown.
Future<bool?> showNotificationPermissionDialog(BuildContext context) async {
  if (!context.mounted) return null;
  final l10n = context.l10n;
  return showConfirmDialog(
    context,
    title: l10n.notificationPermissionTitle,
    body: l10n.notificationPermissionBody,
    cancelLabel: l10n.notificationPermissionNotNow,
    confirmLabel: l10n.notificationPermissionAllow,
  );
}
