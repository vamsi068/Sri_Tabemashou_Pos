import 'package:web/web.dart' as web;
import 'pos_session_storage.dart';

class _WebLocalSessionStorage implements PosSessionStorage {
  _WebLocalSessionStorage(this._storageKey);

  final String _storageKey;

  @override
  String? read() {
    try {
      return web.window.localStorage.getItem(_storageKey);
    } catch (_) {
      return null;
    }
  }

  @override
  void write(String value) {
    try {
      web.window.localStorage.setItem(_storageKey, value);
    } catch (_) {}
  }

  @override
  void clear() {
    try {
      web.window.localStorage.removeItem(_storageKey);
    } catch (_) {}
  }
}

PosSessionStorage createPlatformSessionStorage() =>
    _WebLocalSessionStorage('sri_tabemashou_pos_session_v1');

PosSessionStorage createPlatformSessionStorageForKey(String key) =>
    _WebLocalSessionStorage(key);
