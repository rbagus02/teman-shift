import 'package:flutter/material.dart';

/// Satu baris jadwal personil pada bulan tertentu.
class EmployeeScheduleRecord {
  const EmployeeScheduleRecord({
    required this.name,
    required this.shifts,
  });

  final String name;
  final List<String> shifts;

  /// Mengambil kode shift pada tanggal 1..N. Mengembalikan null jika di luar rentang.
  String? shiftForDay(int day) {
    if (day < 1 || day > shifts.length) {
      return null;
    }
    return shifts[day - 1];
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'shifts': shifts,
      };

  factory EmployeeScheduleRecord.fromJson(Map<String, dynamic> json) {
    final rawShifts = json['shifts'] as List<dynamic>? ?? const [];
    return EmployeeScheduleRecord(
      name: (json['name'] as String? ?? '').trim(),
      shifts: rawShifts
          .map((item) => item.toString().trim().toUpperCase())
          .toList(growable: false),
    );
  }
}

/// Jadwal satu bulan penuh untuk seluruh personil.
class MonthlySchedule {
  const MonthlySchedule({
    required this.year,
    required this.month,
    required this.records,
  });

  final int year;
  final int month;
  final List<EmployeeScheduleRecord> records;

  int get daysInMonth => DateUtils.getDaysInMonth(year, month);

  bool matchesYearMonth(DateTime date) =>
      year == date.year && month == date.month;

  EmployeeScheduleRecord? findByName(String? targetName) {
    if (targetName == null || targetName.trim().isEmpty) {
      return null;
    }
    final normalizedTarget = targetName.trim();
    for (final record in records) {
      if (record.name == normalizedTarget) {
        return record;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'year': year,
        'month': month,
        'records': records.map((record) => record.toJson()).toList(),
      };

  factory MonthlySchedule.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'] as List<dynamic>? ?? const [];
    return MonthlySchedule(
      year: (json['year'] as num).toInt(),
      month: (json['month'] as num).toInt(),
      records: rawRecords
          .whereType<Map<String, dynamic>>()
          .map(EmployeeScheduleRecord.fromJson)
          .toList(growable: false),
    );
  }
}

const Object _unset = Object();

/// Root state penyimpanan lokal sesuai SPEC.md Bagian 3.C (maksimal 2 slot jadwal).
class AppScheduleStore {
  const AppScheduleStore({
    this.selectedUserName,
    this.activeSchedule,
    this.upcomingSchedule,
  });

  final String? selectedUserName;
  final MonthlySchedule? activeSchedule;
  final MonthlySchedule? upcomingSchedule;

  AppScheduleStore copyWith({
    Object? selectedUserName = _unset,
    Object? activeSchedule = _unset,
    Object? upcomingSchedule = _unset,
  }) {
    return AppScheduleStore(
      selectedUserName: identical(selectedUserName, _unset)
          ? this.selectedUserName
          : selectedUserName as String?,
      activeSchedule: identical(activeSchedule, _unset)
          ? this.activeSchedule
          : activeSchedule as MonthlySchedule?,
      upcomingSchedule: identical(upcomingSchedule, _unset)
          ? this.upcomingSchedule
          : upcomingSchedule as MonthlySchedule?,
    );
  }

  Map<String, dynamic> toJson() => {
        'selected_user_name': selectedUserName,
        'active_schedule': activeSchedule?.toJson(),
        'upcoming_schedule': upcomingSchedule?.toJson(),
      };

  factory AppScheduleStore.fromJson(Map<String, dynamic> json) {
    final rawActive = json['active_schedule'];
    final rawUpcoming = json['upcoming_schedule'];
    return AppScheduleStore(
      selectedUserName: (json['selected_user_name'] as String?)?.trim(),
      activeSchedule: rawActive is Map<String, dynamic>
          ? MonthlySchedule.fromJson(rawActive)
          : null,
      upcomingSchedule: rawUpcoming is Map<String, dynamic>
          ? MonthlySchedule.fromJson(rawUpcoming)
          : null,
    );
  }
}
