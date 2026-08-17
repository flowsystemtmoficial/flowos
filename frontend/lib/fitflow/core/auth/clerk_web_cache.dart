import 'dart:async';
import 'dart:io' as io;
import 'package:clerk_auth/clerk_auth.dart' as clerk;
import 'package:clerk_flutter/src/utils/clerk_file_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WebClerkPersistor implements clerk.Persistor {
  SharedPreferences? _prefs;

  @override
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  @override
  void terminate() {}

  @override
  FutureOr<T?> read<T>(String key) {
    if (_prefs == null) return null;
    final val = _prefs!.getString(key);
    if (val != null) {
      return val as T?; // Typically Clerk stores Strings
    }
    return null;
  }

  @override
  FutureOr<void> write<T>(String key, T value) async {
    if (value is String) {
      await _prefs?.setString(key, value);
    }
  }

  @override
  FutureOr<void> delete(String key) async {
    await _prefs?.remove(key);
  }
}

class WebClerkFileCache implements ClerkFileCache {
  @override
  Future<void> initialize() async {}

  @override
  void terminate() {}

  @override
  Stream<io.File> stream(Uri uri, {Duration ttl = ClerkFileCache.defaultTTL, Map<String, String>? headers}) async* {
    // Yield nothing on web, so it falls back to a SizedBox instead of crashing on Image.file
  }
}
