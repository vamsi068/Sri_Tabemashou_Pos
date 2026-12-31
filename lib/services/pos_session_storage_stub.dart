import 'pos_session_storage.dart';

class InMemoryPosSessionStorage implements PosSessionStorage {
  String? _value;

  @override
  String? read() => _value;

  @override
  void write(String value) => _value = value;

  @override
  void clear() => _value = null;
}

PosSessionStorage createPlatformSessionStorage() => InMemoryPosSessionStorage();

PosSessionStorage createPlatformSessionStorageForKey(String key) =>
    InMemoryPosSessionStorage();
