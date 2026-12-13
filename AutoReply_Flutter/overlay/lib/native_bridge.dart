import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Talks to the Kotlin side (MainActivity.kt) over a MethodChannel.
class NativeBridge {
  static const _ch = MethodChannel('auto_reply/native');

  static Future<AppConfig> loadConfig() async {
    final s = await _ch.invokeMethod<String>('getConfig');
    if (s == null || s.isEmpty) return AppConfig();
    try {
      return AppConfig.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return AppConfig();
    }
  }

  static Future<void> saveConfig(AppConfig c) =>
      _ch.invokeMethod('saveConfig', jsonEncode(c.toJson()));

  static Future<List<LogEntry>> loadLog() async {
    final s = await _ch.invokeMethod<String>('getLog');
    if (s == null || s.isEmpty) return [];
    try {
      return (jsonDecode(s) as List)
          .map((e) => LogEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearLog() => _ch.invokeMethod('clearLog');

  static Future<bool> hasPermission() async =>
      await _ch.invokeMethod<bool>('hasPermission') ?? false;

  static Future<void> openPermissionSettings() =>
      _ch.invokeMethod('openPermissionSettings');
}
