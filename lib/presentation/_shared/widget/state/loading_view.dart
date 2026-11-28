import 'package:material_ui/material_ui.dart';

/// The app's loading indicator, centered in the space it gets. A project with
/// a branded indicator changes it here.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}
