import 'package:flutter_test/flutter_test.dart';
import 'package:teman_shift/services/schedule_parser.dart';

void main() {
  group('ScheduleParser', () {
    test('QA-01: parses sample TSV and strips trailing tabs cleanly', () {
      const sample =
          'Alfat Mahardika\tL\tL\tP3\tL\tL\tP1\tP3\tL\tL\tP1\tP3\tL\tL\tP1\tP2\tP3\tP3\tL\tL\tP1\tP1\tP1\tP2\tP3\tL\tL\tC\tC\tC\tC\tL\r\n'
          'Rio Bagus Setiawan\tL\tL\tP2\tL\tP2\tL\tP2\tL\tL\tP1\tP1\tP1\tP3\tL\tL\tP1\tP1\tP3\tL\tL\tP1\tP1\tP2\tL\tP1\tP3\tL\tL\tP2\tP2\tP2\n'
          '\n'
          'Sulis Tiyah\tP1\tP2\tL\tL\tL\tP2\tP2\tP2\tP2\tL\tL\tP2\tP2\tP2\tP2\tP2\tL\tL\tL\tL\tL\tP2\tP2\tP2\tP2\tL\tL\tL\tP1\tP1\tP1\t\t\t\t\n';

      final result = ScheduleParser.parse(sample);

      expect(result.records.length, 3);
      expect(result.parsedDays, 31);
      expect(result.records[2].name, 'Sulis Tiyah');
      expect(result.records[2].shifts.length, 31);
      expect(result.records[2].shifts.last, 'P1');
    });

    test('normalizes shift codes to uppercase and trimmed', () {
      const input = 'Budi\t p1 \t r \tp2\tl\tc';
      final result = ScheduleParser.parse(input);

      expect(result.records.single.shifts, ['P1', 'R', 'P2', 'L', 'C']);
      expect(result.parsedDays, 5);
    });

    test('QA-08: throws ScheduleParseException on plain non-tabbed text', () {
      expect(
        () => ScheduleParser.parse('Ini teks acak tanpa tab sama sekali'),
        throwsA(isA<ScheduleParseException>()),
      );
    });

    test('throws ScheduleParseException when row has only name and trailing tabs', () {
      expect(
        () => ScheduleParser.parse('Nama Saja\t\t\t'),
        throwsA(isA<ScheduleParseException>()),
      );
    });
  });
}
