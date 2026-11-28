import 'package:material_ui/material_ui.dart';

extension ScaffoldMessengerStateMessage on ScaffoldMessengerState {
  /// Shows [text] in a SnackBar in place of any shown or queued one (FDB-1).
  void showMessage(String text, {SnackBarAction? action}) {
    clearSnackBars();
    showSnackBar(SnackBar(content: Text(text), action: action));
  }
}
