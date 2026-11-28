# Feedback

How the app shows short messages (SnackBars) on every screen. The text of each message and
when it appears belong to the requirements of its area.

## Requirements

- **FDB-1** A new message replaces the message on screen at once; messages never wait in a
  queue.
  - **FDB-1.1** GIVEN a message is shown WHEN another message appears THEN the first one hides and the
    new one is shown without waiting for the first to time out
  - **FDB-1.2** GIVEN several messages appear in quick succession WHEN the last one appears THEN it is
    shown at once and none of the earlier ones is shown after it

## Implementation notes

- Every message is shown with `showMessage` of `ScaffoldMessengerStateMessage`
  (`presentation/_shared/widget/snack_bar`), which clears the queue of its
  `ScaffoldMessenger` before it shows the new SnackBar (FDB-1). `tool/check_architecture.dart`
  rejects `showSnackBar` anywhere else in `lib/`.

Retired: none
