import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/models.dart';

/// Local persistence: preferences, secure AniList token, watch progress and
/// lightweight metadata cache.
class LocalStore {
  static const _kSettings = 'zenkai.settings.v1';
  static const _kProgress = 'zenkai.progress.v1';
  static const _kToken = 'zenkai.anilist.token';
  static const _kCachePrefix = 'zenkai.cache.v1.';

  final SharedPreferences prefs;
  final FlutterSecureStorage _secure;
  LocalStore(this.prefs) : _secure = const FlutterSecureStorage();

  // ----- Settings -----
  AppSettings loadSettings() {
    final raw = prefs.getString(_kSettings);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  // ----- Token -----
  Future<String?> readToken() async {
    try {
      return await _secure.read(key: _kToken);
    } catch (_) {
      return prefs.getString(_kToken);
    }
  }

  Future<void> writeToken(String? token) async {
    try {
      if (token == null) {
        await _secure.delete(key: _kToken);
      } else {
        await _secure.write(key: _kToken, value: token);
      }
    } catch (_) {
      // Fallback for platforms without secure storage support.
      if (token == null) {
        await prefs.remove(_kToken);
      } else {
        await prefs.setString(_kToken, token);
      }
    }
    if (token == null) await prefs.remove(_kToken);
  }

  // ----- Watch progress -----
  Map<int, WatchProgress> loadProgress() {
    final raw = prefs.getString(_kProgress);
    if (raw == null) return {};
    try {
      final list = jsonDecode(raw) as List;
      final map = <int, WatchProgress>{};
      for (final item in list.whereType<Map>()) {
        final p = WatchProgress.fromJson(Map<String, dynamic>.from(item));
        map[p.animeId] = p;
      }
      return map;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveProgress(Map<int, WatchProgress> progress) async {
    final sorted = progress.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await prefs.setString(_kProgress, jsonEncode(sorted.map((e) => e.toJson()).toList()));
  }

  // ----- JSON cache -----
  Future<void> putJson(String key, dynamic value) async {
    try {
      await prefs.setString('$_kCachePrefix$key', jsonEncode({
        'at': DateTime.now().millisecondsSinceEpoch,
        'data': value,
      }));
    } catch (_) {
      // Cache is best-effort.
    }
  }

  dynamic getJson(String key) {
    final raw = prefs.getString('$_kCachePrefix$key');
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return json['data'];
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCache() async {
    final keys = prefs.getKeys().where((k) => k.startsWith(_kCachePrefix)).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  int cacheSizeBytes() {
    var total = 0;
    for (final k in prefs.getKeys()) {
      if (k.startsWith(_kCachePrefix)) {
        total += (prefs.getString(k) ?? '').length;
      }
    }
    // Include image cache estimate placeholder from stored files if reported.
    return total;
  }
}
