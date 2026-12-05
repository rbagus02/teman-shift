import '../models/schedule_models.dart';

/// Hasil parsing teks jadwal yang ditempel dari Excel Online.
class ScheduleParseResult {
  const ScheduleParseResult({
    required this.records,
    required this.parsedDays,
  });

  final List<EmployeeScheduleRecord> records;
  final int parsedDays;
}

class ScheduleParseException implements Exception {
  const ScheduleParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Parser input copy-paste tabel Excel Online sesuai SPEC.md Bagian 3.A dan 3.B.
class ScheduleParser {
  ScheduleParser._();

  static final RegExp _trailingTabsAndSpaces = RegExp(r'[\t\s]+$');

  static ScheduleParseResult parse(String rawText) {
    final rawLines = rawText.split(RegExp(r'\r?\n'));
    final rawEntries = <({String name, List<String> shifts})>[];
    final dayCountFrequency = <int, int>{};

    for (final line in rawLines) {
      if (line.trim().isEmpty) {
        continue;
      }

      // Hapus tab dan spasi berlebih hanya di ujung kanan baris.
      final sanitizedLine = line.replaceAll(_trailingTabsAndSpaces, '');
      if (sanitizedLine.isEmpty) {
        continue;
      }

      final columns = sanitizedLine.split('\t');
      if (columns.length < 2) {
        throw const ScheduleParseException(
          'Format tabel jadwal tidak valid. Pastikan Anda menyalin tabel dari Excel (dipisahkan Tab) yang berisi nama dan kode shift.',
        );
      }

      final firstCol = columns[0].trim();
      final secondCol = columns[1].trim();

      // Abaikan baris header tanggal jika ikut tersalin (misal: "" atau "NAMA" diikuti "1").
      if (_isHeaderRow(firstCol, secondCol)) {
        continue;
      }

      if (firstCol.isEmpty) {
        throw const ScheduleParseException(
          'Format tabel jadwal tidak valid. Ditemukan baris tanpa nama personil.',
        );
      }

      final shifts = columns
          .sublist(1)
          .map((cell) => cell.trim().toUpperCase())
          .toList(growable: false);

      if (shifts.isEmpty) {
        throw const ScheduleParseException(
          'Format tabel jadwal tidak valid. Setiap baris harus memiliki minimal satu kolom kode shift.',
        );
      }

      rawEntries.add((name: firstCol, shifts: shifts));
      final count = shifts.length;
      dayCountFrequency[count] = (dayCountFrequency[count] ?? 0) + 1;
    }

    if (rawEntries.isEmpty) {
      throw const ScheduleParseException(
        'Teks kosong atau tidak ditemukan baris personil yang valid.',
      );
    }

    // Hitung jumlah kolom shift terbanyak agar panjang kolom tiap baris seragam.
    var maxShiftCols = 0;
    for (final entry in rawEntries) {
      if (entry.shifts.length > maxShiftCols) {
        maxShiftCols = entry.shifts.length;
      }
    }

    final records = rawEntries.map((entry) {
      if (entry.shifts.length < maxShiftCols) {
        final paddedShifts = List<String>.of(entry.shifts)
          ..addAll(List.filled(maxShiftCols - entry.shifts.length, ''));
        return EmployeeScheduleRecord(name: entry.name, shifts: paddedShifts);
      }
      return EmployeeScheduleRecord(name: entry.name, shifts: entry.shifts);
    }).toList(growable: false);

    final parsedDays = _resolveMajorityOrMaxDayCount(dayCountFrequency);
    return ScheduleParseResult(records: records, parsedDays: parsedDays);
  }

  static bool _isHeaderRow(String firstCol, String secondCol) {
    final normalizedFirst = firstCol.toUpperCase();
    final isNameHeader = normalizedFirst.isEmpty ||
        normalizedFirst == 'NAMA' ||
        normalizedFirst == 'NAME';
    return isNameHeader && secondCol == '1';
  }

  static int _resolveMajorityOrMaxDayCount(Map<int, int> frequency) {
    var bestCount = 0;
    var bestFreq = -1;

    frequency.forEach((dayCount, freq) {
      if (freq > bestFreq || (freq == bestFreq && dayCount > bestCount)) {
        bestFreq = freq;
        bestCount = dayCount;
      }
    });

    return bestCount;
  }
}