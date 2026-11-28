import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// A centered message that fills a screen's body, with an optional action
/// below it: a guest, empty, not-found or failure state.
class MessageView extends StatelessWidget {
  /// A message with its main button, if any.
  const MessageView({required this.text, this.action, super.key})
    : padding = AppSpacing.content,
      gap = AppSpacing.item;

  /// A message with a secondary action, such as a retry.
  const MessageView.withSecondaryAction({
    required this.text,
    required Widget this.action,
    super.key,
  }) : padding = AppSpacing.content,
       gap = AppSpacing.inline;

  /// A message that says there is nothing to show.
  const MessageView.empty({required this.text, super.key})
    : action = null,
      padding = AppSpacing.emptyState,
      gap = 0;

  final String text;
  final Widget? action;
  final double padding;

  /// The space between [text] and [action].
  final double gap;

  @override
  Widget build(BuildContext context) {
    final message = Center(
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            Text(text, textAlign: TextAlign.center),
            ?action,
          ],
        ),
      ),
    );
    // Centered while it fits, scrolled when it is taller than its space
    // (ACC-4). Inside a list the height is unbounded and the list scrolls.
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: message,
              ),
            )
          : message,
    );
  }
}
