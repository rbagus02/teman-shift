import 'package:flutter/material.dart';

import '../models/schedule_models.dart';

enum ScheduleTargetSlot {
  active,
  upcoming,
}

class SchedulePasteTarget {
  const SchedulePasteTarget({
    required this.year,
    required this.month,
    required this.slot,
    required this.expectedDays,
  });

  final int year;
  final int month;
  final ScheduleTargetSlot slot;
  final int expectedDays;
}

enum ShiftStatusKind {
  working,
  offDay,
  leave,
  unavailable,
}

/// Informasi daftar personil pada shift tertentu (sebelum, sesudah, atau saat libur).
class AdjacentShiftInfo {
  const AdjacentShiftInfo({
    required this.shiftLabel,
    required this.names,
    this.unavailableMessage,
  });

  final String shiftLabel;
  final List<String> names;
  final String? unavailableMessage;
}

class ShiftEvaluation {
  const ShiftEvaluation({
    required this.kind,
    required this.normalizedCode,
    required this.statusTitle,
    required this.colleagues,
    this.offOrLeaveMessage,
    this.previousShift,
    this.nextShift,
    this.offDayShiftGroups = const [],
  });

  final ShiftStatusKind kind;
  final String normalizedCode;
  final String statusTitle;
  final List<String> colleagues;
  final String? offOrLeaveMessage;
  final AdjacentShiftInfo? previousShift;
  final AdjacentShiftInfo? nextShift;
  final List<AdjacentShiftInfo> offDayShiftGroups;
}

/// Logika bisnis waktu, transisi bulan, dan pencocokan shift sesuai SPEC.md Bagian 2.
class ShiftLogic {
  ShiftLogic._();

  /// Bagian 2.A: Cutoff jam 07:00 pagi.
  /// Sebelum pukul 07:00 membaca tanggal kemarin (H-1), mulai 07:00 membaca hari ini (H).
  static DateTime computeEffectiveDate(DateTime now) {
    if (now.hour < 7) {
      return DateTime(now.year, now.month, now.day - 1);
    }
    return DateTime(now.year, now.month, now.day);
  }

  static bool isShowingYesterdayShift(DateTime now) => now.hour < 7;

  /// Bagian 2.B: Penentuan target bulan saat paste jadwal (Dinamis H-3).
  static SchedulePasteTarget determinePasteTarget(DateTime now) {
    final daysInCurrentMonth = DateUtils.getDaysInMonth(now.year, now.month);
    final thresholdDay = daysInCurrentMonth - 3;

    if (now.day <= thresholdDay) {
      return SchedulePasteTarget(
        year: now.year,
        month: now.month,
        slot: ScheduleTargetSlot.active,
        expectedDays: daysInCurrentMonth,
      );
    }

    final nextMonth = DateTime(now.year, now.month + 1, 1);
    return SchedulePasteTarget(
      year: nextMonth.year,
      month: nextMonth.month,
      slot: ScheduleTargetSlot.upcoming,
      expectedDays: DateUtils.getDaysInMonth(nextMonth.year, nextMonth.month),
    );
  }

  /// Bagian 2.C: Transisi otomatis pergantian bulan.
  /// Mempromosikan upcoming_schedule menjadi active_schedule saat effectiveDate
  /// memasuki bulan & tahun milik upcoming_schedule (tgl 1 pukul >= 07:00).
  static AppScheduleStore applyMonthTransitionIfNeeded(
    AppScheduleStore store,
    DateTime effectiveDate,
  ) {
    final upcoming = store.upcomingSchedule;
    if (upcoming == null) {
      return store;
    }

    if (upcoming.matchesYearMonth(effectiveDate)) {
      return store.copyWith(
        activeSchedule: upcoming,
        upcomingSchedule: null,
      );
    }

    return store;
  }

  /// Mengecek apakah active_schedule sudah kedaluwarsa untuk effectiveDate.
  static bool isActiveScheduleOutdated(
    MonthlySchedule? activeSchedule,
    DateTime effectiveDate,
  ) {
    if (activeSchedule == null) {
      return false;
    }
    return !activeSchedule.matchesYearMonth(effectiveDate);
  }

  /// Bagian 2.E & 2.F: Pencocokan kode shift (termasuk P1A/Annex), rekan satu shift,
  /// shift sebelum/sesudah, serta daftar shift P1/P2/P3 saat pengguna Libur (L).
  static ShiftEvaluation evaluateShift({
    required MonthlySchedule schedule,
    MonthlySchedule? upcomingSchedule,
    required String activeUserName,
    required DateTime effectiveDate,
  }) {
    final activeRecord = schedule.findByName(activeUserName);
    if (activeRecord == null) {
      return const ShiftEvaluation(
        kind: ShiftStatusKind.unavailable,
        normalizedCode: '',
        statusTitle: 'Data Tidak Ditemukan',
        colleagues: [],
      );
    }

    final maxDays = schedule.daysInMonth;
    final day = effectiveDate.day;
    if (day < 1 || day > maxDays) {
      return const ShiftEvaluation(
        kind: ShiftStatusKind.unavailable,
        normalizedCode: '',
        statusTitle: 'Tanggal Tidak Tersedia',
        colleagues: [],
      );
    }

    final rawCode = activeRecord.shiftForDay(day);
    final code = rawCode?.trim().toUpperCase() ?? '';

    if (code.isEmpty) {
      return const ShiftEvaluation(
        kind: ShiftStatusKind.unavailable,
        normalizedCode: '',
        statusTitle: 'Jadwal Tidak Tersedia',
        colleagues: [],
      );
    }

    if (code == 'L') {
      final offDayGroups = [
        AdjacentShiftInfo(
          shiftLabel: 'P1 / R',
          names: _collectPersonnelByShiftGroup(
            schedule: schedule,
            day: day,
            targetGroup: 'MORNING_GROUP',
          ),
        ),
        AdjacentShiftInfo(
          shiftLabel: 'P2',
          names: _collectPersonnelByShiftGroup(
            schedule: schedule,
            day: day,
            targetGroup: 'P2',
          ),
        ),
        AdjacentShiftInfo(
          shiftLabel: 'P3',
          names: _collectPersonnelByShiftGroup(
            schedule: schedule,
            day: day,
            targetGroup: 'P3',
          ),
        ),
      ];

      return ShiftEvaluation(
        kind: ShiftStatusKind.offDay,
        normalizedCode: 'L',
        statusTitle: 'Libur',
        colleagues: const [],
        offOrLeaveMessage: 'Anda Libur',
        offDayShiftGroups: offDayGroups,
      );
    }

    if (code == 'C') {
      return const ShiftEvaluation(
        kind: ShiftStatusKind.leave,
        normalizedCode: 'C',
        statusTitle: 'Cuti',
        colleagues: [],
        offOrLeaveMessage: 'Anda Cuti',
      );
    }

    final colleagues = <String>[];
    for (final record in schedule.records) {
      if (record.name == activeRecord.name) {
        continue;
      }
      final otherCode = record.shiftForDay(day)?.trim().toUpperCase() ?? '';
      if (_isMatchingShift(code, otherCode)) {
        colleagues.add(_formatColleagueDisplayName(record.name, otherCode));
      }
    }

    final adjacent = _evaluateAdjacentShifts(
      schedule: schedule,
      upcomingSchedule: upcomingSchedule,
      userCode: code,
      day: day,
      maxDays: maxDays,
    );

    return ShiftEvaluation(
      kind: ShiftStatusKind.working,
      normalizedCode: code,
      statusTitle: _formatShiftTitle(code),
      colleagues: colleagues,
      previousShift: adjacent.previous,
      nextShift: adjacent.next,
    );
  }

  /// Bagian 2.F: Menghitung pekerja shift sebelum & sesudah pengguna aktif.
  static ({AdjacentShiftInfo? previous, AdjacentShiftInfo? next})
      _evaluateAdjacentShifts({
    required MonthlySchedule schedule,
    required MonthlySchedule? upcomingSchedule,
    required String userCode,
    required int day,
    required int maxDays,
  }) {
    if (_isMorningShiftGroup(userCode)) {
      // Shift sebelum P1/P1A/R adalah P3 pada hari kemarin (D - 1).
      final AdjacentShiftInfo prev;
      if (day == 1) {
        prev = const AdjacentShiftInfo(
          shiftLabel: 'P3',
          names: [],
          unavailableMessage: 'Data jadwal bulan sebelumnya tidak tersedia',
        );
      } else {
        prev = AdjacentShiftInfo(
          shiftLabel: 'P3',
          names: _collectPersonnelByShiftGroup(
            schedule: schedule,
            day: day - 1,
            targetGroup: 'P3',
          ),
        );
      }

      // Shift setelah P1/P1A/R adalah P2 pada hari yang sama (D).
      final next = AdjacentShiftInfo(
        shiftLabel: 'P2',
        names: _collectPersonnelByShiftGroup(
          schedule: schedule,
          day: day,
          targetGroup: 'P2',
        ),
      );

      return (previous: prev, next: next);
    }

    if (userCode == 'P2') {
      // Shift sebelum P2 adalah P1/P1A/R pada hari yang sama (D).
      final prev = AdjacentShiftInfo(
        shiftLabel: 'P1 / R',
        names: _collectPersonnelByShiftGroup(
          schedule: schedule,
          day: day,
          targetGroup: 'MORNING_GROUP',
        ),
      );

      // Shift setelah P2 adalah P3 pada hari yang sama (D).
      final next = AdjacentShiftInfo(
        shiftLabel: 'P3',
        names: _collectPersonnelByShiftGroup(
          schedule: schedule,
          day: day,
          targetGroup: 'P3',
        ),
      );

      return (previous: prev, next: next);
    }

    if (userCode == 'P3') {
      // Shift sebelum P3 adalah P2 pada hari yang sama (D).
      final prev = AdjacentShiftInfo(
        shiftLabel: 'P2',
        names: _collectPersonnelByShiftGroup(
          schedule: schedule,
          day: day,
          targetGroup: 'P2',
        ),
      );

      // Shift setelah P3 adalah P1/P1A/R pada hari esok (D + 1).
      final AdjacentShiftInfo next;
      if (day < maxDays) {
        next = AdjacentShiftInfo(
          shiftLabel: 'P1 / R',
          names: _collectPersonnelByShiftGroup(
            schedule: schedule,
            day: day + 1,
            targetGroup: 'MORNING_GROUP',
          ),
        );
      } else {
        final expectedNextMonth = DateTime(schedule.year, schedule.month + 1, 1);
        final hasValidUpcoming = upcomingSchedule != null &&
            upcomingSchedule.matchesYearMonth(expectedNextMonth);

        if (hasValidUpcoming) {
          next = AdjacentShiftInfo(
            shiftLabel: 'P1 / R',
            names: _collectPersonnelByShiftGroup(
              schedule: upcomingSchedule,
              day: 1,
              targetGroup: 'MORNING_GROUP',
            ),
          );
        } else {
          next = const AdjacentShiftInfo(
            shiftLabel: 'P1 / R',
            names: [],
            unavailableMessage: 'Jadwal bulan berikutnya belum tersedia',
          );
        }
      }

      return (previous: prev, next: next);
    }

    return (previous: null, next: null);
  }

  static List<String> _collectPersonnelByShiftGroup({
    required MonthlySchedule schedule,
    required int day,
    required String targetGroup,
  }) {
    final result = <String>[];
    for (final record in schedule.records) {
      final code = record.shiftForDay(day)?.trim().toUpperCase() ?? '';
      final matches = switch (targetGroup) {
        'MORNING_GROUP' => _isMorningShiftGroup(code),
        _ => code == targetGroup,
      };
      if (matches) {
        result.add(_formatColleagueDisplayName(record.name, code));
      }
    }
    return result;
  }

  static bool _isMorningShiftGroup(String code) =>
      code == 'P1' || code == 'P1A' || code == 'R';

  static bool _isMatchingShift(String userCode, String otherCode) {
    if (_isMorningShiftGroup(userCode)) {
      return _isMorningShiftGroup(otherCode);
    }
    return otherCode == userCode;
  }

  static String _formatColleagueDisplayName(String name, String shiftCode) {
    if (shiftCode == 'P1A') {
      return '$name (Annex)';
    }
    return name;
  }

  static String _formatShiftTitle(String code) {
    switch (code) {
      case 'P1':
        return 'Shift P1';
      case 'P1A':
        return 'Shift P1 (Annex)';
      case 'R':
        return 'Reguler (R)';
      case 'P2':
        return 'Shift P2';
      case 'P3':
        return 'Shift P3';
      default:
        return 'Shift $code';
    }
  }
}