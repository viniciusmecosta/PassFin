import 'dart:async';

void Function()? onQueuedWriteRejected;

Future<bool> confirmOrQueue(Future<void> write) {
  var queued = false;
  final confirmed = write.then((_) => true);
  unawaited(
    confirmed.then<void>(
      (_) {},
      onError: (_) {
        if (queued) onQueuedWriteRejected?.call();
      },
    ),
  );
  return confirmed.timeout(
    const Duration(seconds: 5),
    onTimeout: () {
      queued = true;
      return false;
    },
  );
}

void queueWrite(Future<void> write) => unawaited(
  write.then<void>((_) {}, onError: (_) => onQueuedWriteRejected?.call()),
);
