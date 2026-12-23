Future<bool> confirmOrQueue(Future<void> write) => write
    .then((_) => true)
    .timeout(const Duration(seconds: 5), onTimeout: () => false);
