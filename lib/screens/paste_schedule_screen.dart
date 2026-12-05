import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/schedule_models.dart';
import '../services/schedule_parser.dart';
import '../services/shift_logic.dart';
import '../utils/indonesian_date.dart';

/// Hasil penyimpanan jadwal baru dari layar input clipboard.
class PasteScheduleOutcome {
  const PasteScheduleOutcome({
    required this.schedule,
    required this.slot,
  });

  final MonthlySchedule schedule;
  final ScheduleTargetSlot slot;
}

/// Layar input untuk menempel jadwal dari clipboard Excel Online.
class PasteScheduleScreen extends StatefulWidget {
  const PasteScheduleScreen({
    super.key,
    required this.isFirstRun,
    this.onCompleted,
  });

  final bool isFirstRun;
  final ValueChanged<PasteScheduleOutcome>? onCompleted;

  @override
  State<PasteScheduleScreen> createState() => _PasteScheduleScreenState();
}

class _PasteScheduleScreenState extends State<PasteScheduleScreen> {
  String? _errorMessage;
  bool _isProcessing = false;

  Future<void> _handlePasteFromClipboard() async {
    if (_isProcessing) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final rawText = clipboardData?.text ?? '';

      if (rawText.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _errorMessage =
              'Clipboard kosong. Salin tabel jadwal dari Excel Online terlebih dahulu.';
        });
        return;
      }

      final parseResult = ScheduleParser.parse(rawText);
      final now = DateTime.now();
      final target = ShiftLogic.determinePasteTarget(now);

      if (parseResult.parsedDays != target.expectedDays) {
        if (!mounted) return;
        final confirmed = await _showDayCountMismatchDialog(
          monthLabel:
              IndonesianDateFormatter.formatMonthYear(target.year, target.month),
          expectedDays: target.expectedDays,
          parsedDays: parseResult.parsedDays,
        );
        if (!confirmed) {
          return;
        }
      }

      final newSchedule = MonthlySchedule(
        year: target.year,
        month: target.month,
        records: parseResult.records,
      );

      final outcome = PasteScheduleOutcome(
        schedule: newSchedule,
        slot: target.slot,
      );

      if (!mounted) return;
      if (widget.onCompleted != null) {
        widget.onCompleted!(outcome);
      } else {
        Navigator.of(context).pop(outcome);
      }
    } on ScheduleParseException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal membaca clipboard. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<bool> _showDayCountMismatchDialog({
    required String monthLabel,
    required int expectedDays,
    required int parsedDays,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Jumlah Hari Tidak Sesuai'),
        content: Text(
          'Bulan $monthLabel memiliki $expectedDays hari, namun data yang Anda tempel berisi $parsedDays hari. Apakah Anda tetap ingin menyimpan data ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Tetap Simpan'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final target = ShiftLogic.determinePasteTarget(now);
    final targetLabel =
        IndonesianDateFormatter.formatMonthYear(target.year, target.month);
    final slotNote = target.slot == ScheduleTargetSlot.upcoming
        ? 'Input H-3 akhir bulan: jadwal akan disimpan sebagai antrean bulan $targetLabel dan aktif otomatis tanggal 1 pukul 07:00.'
        : 'Jadwal akan disimpan untuk bulan berjalan ($targetLabel).';

    return Scaffold(
      appBar: widget.isFirstRun
          ? null
          : AppBar(
              title: const Text('Update Jadwal'),
            ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.content_paste_go_outlined,
                      size: 56,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.isFirstRun
                          ? 'Teman Shift'
                          : 'Perbarui Jadwal Shift',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Salin seluruh baris tabel jadwal dari Excel Online (Nama + kode shift tanggal 1 s.d. akhir bulan), lalu tekan tombol di bawah ini.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                slotNote,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        elevation: 0,
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: theme.colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed:
                          _isProcessing ? null : _handlePasteFromClipboard,
                      icon: const Icon(Icons.paste),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          _isProcessing
                              ? 'Memproses...'
                              : 'Tempel Jadwal dari Clipboard',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
