/// Utilitas pemformatan tanggal bahasa Indonesia tanpa ketergantungan paket eksternal.
class IndonesianDateFormatter {
  IndonesianDateFormatter._();

  static const List<String> _dayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String formatFullDate(DateTime date) {
    final dayName = _dayNames[date.weekday - 1];
    final monthName = _monthNames[date.month - 1];
    return '$dayName, ${date.day} $monthName ${date.year}';
  }

  static String formatMonthYear(int year, int month) {
    final monthName = _monthNames[month - 1];
    return '$monthName $year';
  }
}
