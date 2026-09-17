import 'dart:async';

/// Bounds only the first snapshot, not normal inactivity of a live listener.
/// Late data after a timeout can still recover the view without another login.
Stream<T> withInitialSnapshotDeadline<T>(
  Stream<T> Function() open,
  Duration deadline,
  String stage,
) => Stream<T>.multi((controller) {
  var receivedSignal = false;
  StreamSubscription<T>? subscription;
  final timer = Timer(deadline, () {
    controller.addError(TimeoutException(stage, deadline));
  });
  try {
    subscription = open().listen(
      (data) {
        receivedSignal = true;
        timer.cancel();
        controller.add(data);
      },
      onError: (Object error, StackTrace stack) {
        receivedSignal = true;
        timer.cancel();
        controller.addError(error, stack);
      },
      onDone: () {
        timer.cancel();
        if (!receivedSignal) {
          controller.addError(
            StateError('$stage ended before its first event'),
          );
        }
        controller.close();
      },
    );
  } catch (error, stack) {
    timer.cancel();
    controller.addError(error, stack);
    controller.close();
  }
  controller.onCancel = () {
    timer.cancel();
    return subscription?.cancel();
  };
});
