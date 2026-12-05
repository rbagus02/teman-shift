import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule_models.dart';

/// Penyimpanan lokal minimalis menggunakan SharedPreferences dengan payload JSON tunggal.
class ScheduleStorage {
  ScheduleStorage(this._preferences);

  static const String _storageKey = 'teman_shift_schedule_store_v1';

  final SharedPreferences _preferences;

  static Future<ScheduleStorage> create() async {
    final prefs = await SharedPreferences.getInstance();
    return ScheduleStorage(prefs);
  }

  AppScheduleStore load() {
    final rawJson = _preferences.getString(_storageKey);
    if (rawJson == null || rawJson.trim().isEmpty) {
      return const AppScheduleStore();
    }

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        return AppScheduleStore.fromJson(decoded);
      }
    } catch (_) {
      // Abaikan JSON rusak dan kembalikan state kosong tanpa crash.
    }
    return const AppScheduleStore();
  }

  Future<void> save(AppScheduleStore store) async {
    final encoded = jsonEncode(store.toJson());
    await _preferences.setString(_storageKey, encoded);
  }
}
