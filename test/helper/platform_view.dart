import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers the platform views channel, so a `UiKitView` builds in a widget
/// test: the native view is not created, its place in the layout stays.
void mockPlatformViews(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(
      SystemChannels.platform_views,
      (_) async => null,
    );
  addTearDown(
    () =>
        messenger.setMockMethodCallHandler(SystemChannels.platform_views, null),
  );
}
