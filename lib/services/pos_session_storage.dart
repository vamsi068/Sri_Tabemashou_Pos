import 'pos_session_storage_stub.dart'
    if (dart.library.js_interop) 'pos_session_storage_web.dart' as impl;

abstract class PosSessionStorage {
  String? read();
  void write(String value);
  void clear();

  static PosSessionStorage createDefault() =>
      impl.createPlatformSessionStorage();

  static PosSessionStorage createForKey(String key) =>
      impl.createPlatformSessionStorageForKey(key);
}
