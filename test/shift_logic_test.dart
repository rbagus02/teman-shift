import 'package:flutter_test/flutter_test.dart';
import 'package:teman_shift/models/schedule_models.dart';
import 'package:teman_shift/services/shift_logic.dart';

void main() {
  group('ShiftLogic - Time & Transition Rules', () {
    test('QA-02: cutoff 07:00 reads H-1 before 07:00 and H from 07:00', () {
      final beforeCutoff = DateTime(2026, 12, 5, 6, 59, 59);
      final atCutoff = DateTime(2026, 12, 5, 7, 0, 0);

      expect(ShiftLogic.computeEffectiveDate(beforeCutoff), DateTime(2026, 12, 4));
      expect(ShiftLogic.isShowingYesterdayShift(beforeCutoff), isTrue);

      expect(ShiftLogic.computeEffectiveDate(atCutoff), DateTime(2026, 12, 5));
      expect(ShiftLogic.isShowingYesterdayShift(atCutoff), isFalse);
    });

    test('QA-05: dynamic H-3 threshold routes December and February correctly', () {
      // Desember (31 hari): threshold = 28
      final dec28 = ShiftLogic.determinePasteTarget(DateTime(2026, 12, 28, 10, 0));
      expect(dec28.slot, ScheduleTargetSlot.active);
      expect(dec28.year, 2026);
      expect(dec28.month, 12);
      expect(dec28.expectedDays, 31);

      final dec29 = ShiftLogic.determinePasteTarget(DateTime(2026, 12, 29, 10, 0));
      expect(dec29.slot, ScheduleTargetSlot.upcoming);
      expect(dec29.year, 2027);
      expect(dec29.month, 1);
      expect(dec29.expectedDays, 31);

      // Februari non-kabisat (28 hari): threshold = 25
      final feb25 = ShiftLogic.determinePasteTarget(DateTime(2026, 2, 25, 10, 0));
      expect(feb25.slot, ScheduleTargetSlot.active);
      expect(feb25.year, 2026);
      expect(feb25.month, 2);
      expect(feb25.expectedDays, 28);

      final feb26 = ShiftLogic.determinePasteTarget(DateTime(2026, 2, 26, 10, 0));
      expect(feb26.slot, ScheduleTargetSlot.upcoming);
      expect(feb26.year, 2026);
      expect(feb26.month, 3);
      expect(feb26.expectedDays, 31);
    });

    test('QA-06: promotes upcoming_schedule at 07:00 on day 1, not at 02:00', () {
      const decSchedule = MonthlySchedule(
        year: 2026,
        month: 12,
        records: [
          EmployeeScheduleRecord(name: 'Rio', shifts: ['P1']),
        ],
      );
      const janSchedule = MonthlySchedule(
        year: 2027,
        month: 1,
        records: [
          EmployeeScheduleRecord(name: 'Rio', shifts: ['P2']),
        ],
      );
      const initialStore = AppScheduleStore(
        selectedUserName: 'Rio',
        activeSchedule: decSchedule,
        upcomingSchedule: janSchedule,
      );

      // 1 Januari 02:00 -> effectiveDate = 31 Desember -> tetap pakai Desember
      final effAt2Am = ShiftLogic.computeEffectiveDate(DateTime(2027, 1, 1, 2, 0));
      expect(effAt2Am, DateTime(2026, 12, 31));
      final storeAt2Am =
          ShiftLogic.applyMonthTransitionIfNeeded(initialStore, effAt2Am);
      expect(storeAt2Am.activeSchedule?.month, 12);
      expect(storeAt2Am.upcomingSchedule?.month, 1);

      // 1 Januari 07:00 -> effectiveDate = 1 Januari -> promosi otomatis
      final effAt7Am = ShiftLogic.computeEffectiveDate(DateTime(2027, 1, 1, 7, 0));
      expect(effAt7Am, DateTime(2027, 1, 1));
      final storeAt7Am =
          ShiftLogic.applyMonthTransitionIfNeeded(storeAt2Am, effAt7Am);
      expect(storeAt7Am.activeSchedule?.year, 2027);
      expect(storeAt7Am.activeSchedule?.month, 1);
      expect(storeAt7Am.upcomingSchedule, isNull);
    });
  });

  group('ShiftLogic - Shift Matching Rules', () {
    const schedule = MonthlySchedule(
      year: 2026,
      month: 12,
      records: [
        EmployeeScheduleRecord(name: 'Rio Bagus Setiawan', shifts: ['P1', 'L', 'C']),
        EmployeeScheduleRecord(name: 'Adinda Ayu Fatimah', shifts: ['R', 'P1', 'P2']),
        EmployeeScheduleRecord(name: 'Alfat Mahardika', shifts: ['P1', 'P2', 'P3']),
        EmployeeScheduleRecord(name: 'Sulis Tiyah', shifts: ['P2', 'P3', 'P1']),
      ],
    );

    test('QA-03: P1 and R match bidirectionally and exclude active user', () {
      final rioEval = ShiftLogic.evaluateShift(
        schedule: schedule,
        activeUserName: 'Rio Bagus Setiawan',
        effectiveDate: DateTime(2026, 12, 1),
      );
      expect(rioEval.kind, ShiftStatusKind.working);
      expect(rioEval.statusTitle, 'Shift P1');
      expect(rioEval.colleagues, ['Adinda Ayu Fatimah', 'Alfat Mahardika']);
      expect(rioEval.colleagues, isNot(contains('Rio Bagus Setiawan')));

      final adindaEval = ShiftLogic.evaluateShift(
        schedule: schedule,
        activeUserName: 'Adinda Ayu Fatimah',
        effectiveDate: DateTime(2026, 12, 1),
      );
      expect(adindaEval.kind, ShiftStatusKind.working);
      expect(adindaEval.statusTitle, 'Reguler (R)');
      expect(adindaEval.colleagues, ['Rio Bagus Setiawan', 'Alfat Mahardika']);
      expect(adindaEval.colleagues, isNot(contains('Adinda Ayu Fatimah')));
    });

    test('QA-04: L and C return Anda Libur / Anda Cuti with empty colleagues', () {
      final offEval = ShiftLogic.evaluateShift(
        schedule: schedule,
        activeUserName: 'Rio Bagus Setiawan',
        effectiveDate: DateTime(2026, 12, 2),
      );
      expect(offEval.kind, ShiftStatusKind.offDay);
      expect(offEval.offOrLeaveMessage, 'Anda Libur');
      expect(offEval.colleagues, isEmpty);

      final leaveEval = ShiftLogic.evaluateShift(
        schedule: schedule,
        activeUserName: 'Rio Bagus Setiawan',
        effectiveDate: DateTime(2026, 12, 3),
      );
      expect(leaveEval.kind, ShiftStatusKind.leave);
      expect(leaveEval.offOrLeaveMessage, 'Anda Cuti');
      expect(leaveEval.colleagues, isEmpty);
    });
  });
}
