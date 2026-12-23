import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/core/services/pending_write.dart';

void main() {
  testWidgets('confirms, queues after 5s and never leaks a late error', (
    tester,
  ) async {
    expect(await confirmOrQueue(Future<void>.value()), isTrue);

    final early = Completer<void>();
    final failure = expectLater(confirmOrQueue(early.future), throwsStateError);
    early.completeError(StateError('negado'));
    await failure;

    var rejected = 0;
    onQueuedWriteRejected = () => rejected++;
    addTearDown(() => onQueuedWriteRejected = null);
    final late = Completer<void>();
    bool? confirmed;
    unawaited(confirmOrQueue(late.future).then((value) => confirmed = value));
    await tester.pump(const Duration(seconds: 4));
    expect(confirmed, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(confirmed, isFalse);
    late.completeError(StateError('tarde'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(rejected, 1);
  });
}
