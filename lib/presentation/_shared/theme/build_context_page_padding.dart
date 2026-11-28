import 'package:flutter/widgets.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';

extension BuildContextPagePadding on BuildContext {
  /// The padding of a page's scroll view: the system insets above and below,
  /// which a `ListView` takes by default, plus the page gap, so both scroll
  /// with the content. [top] is 0 where the first item has a gap of its own.
  EdgeInsets pagePadding({double top = AppSpacing.content}) {
    final insets = MediaQuery.paddingOf(this);
    return EdgeInsets.only(
      top: insets.top + top,
      bottom: insets.bottom + AppSpacing.content,
    );
  }
}
