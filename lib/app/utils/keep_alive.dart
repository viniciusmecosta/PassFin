import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

extension KeepAliveFor on Ref {
  void keepAliveFor([Duration duration = const Duration(seconds: 30)]) {
    final link = keepAlive();
    Timer? timer;
    onCancel(() => timer = Timer(duration, link.close));
    onResume(() => timer?.cancel());
    onDispose(() => timer?.cancel());
  }
}
