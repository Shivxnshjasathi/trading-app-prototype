import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal JSON persistence port. The app talks to this, not to
/// `shared_preferences`, so tests can swap in [InMemoryStore].
abstract class KeyValueStore {
  /// Returns the decoded JSON under [key], or null when it is missing or
  /// unreadable (corrupt data must never crash startup).
  Object? read(String key);

  Future<void> write(String key, Object? json);

  Future<void> remove(String key);
}

class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  Object? read(String key) {
    try {
      final raw = _prefs.getString(key);
      return raw == null ? null : jsonDecode(raw);
    } catch (error) {
      debugPrint('Discarding unreadable "$key": $error');
      return null;
    }
  }

  @override
  Future<void> write(String key, Object? json) async {
    try {
      await _prefs.setString(key, jsonEncode(json));
    } catch (error) {
      debugPrint('Failed to persist "$key": $error');
    }
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class InMemoryStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  Object? read(String key) {
    final raw = _data[key];
    return raw == null ? null : jsonDecode(raw);
  }

  @override
  Future<void> write(String key, Object? json) async =>
      _data[key] = jsonEncode(json);

  @override
  Future<void> remove(String key) async => _data.remove(key);
}
