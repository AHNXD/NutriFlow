/// What a fake throws for a read made while "offline".
class Offline implements Exception {
  const Offline();
  @override
  String toString() => 'SocketException: offline';
}

/// The first read fails (the app opened offline); every later read
/// answers. Mixed into a fake repository's fetch.
mixin OfflineOnce {
  var _failed = false;

  void failFirstRead() {
    if (_failed) return;
    _failed = true;
    throw const Offline();
  }
}
