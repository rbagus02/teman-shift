import 'dart:async';

import 'package:flutter/material.dart';

import '../models/schedule_models.dart';
import '../services/schedule_storage.dart';
import '../services/shift_logic.dart';
import '../utils/indonesian_date.dart';
import '../widgets/user_picker_sheet.dart';
import 'paste_schedule_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.storage,
  });

  final ScheduleStorage storage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late AppScheduleStore _store;
  late DateTime _now;
  int _dayOffset = 0;
  Timer? _clockTimer;
  bool _isPromptingUser = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = widget.storage.load();
    _now = DateTime.now();
    _syncTimeAndTransitions(persistIfChanged: true);
    _clockTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _refreshFromSystemClock(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureValidSelectedUserIfNeeded();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshFromSystemClock();
    }
  }

  void _refreshFromSystemClock() {
    if (!mounted) return;
    final latestNow = DateTime.now();
    final previousEffective = ShiftLogic.computeEffectiveDate(_now);
    final nextEffective = ShiftLogic.computeEffectiveDate(latestNow);
    final crossedSevenAm =
        ShiftLogic.isShowingYesterdayShift(_now) !=
        ShiftLogic.isShowingYesterdayShift(latestNow);

    if (previousEffective != nextEffective || crossedSevenAm) {
      setState(() {
        _now = latestNow;
        if (previousEffective != nextEffective) {
          _dayOffset = 0;
        }
        _syncTimeAndTransitions(persistIfChanged: true);
      });
      _ensureValidSelectedUserIfNeeded();
    } else {
      _now = latestNow;
    }
  }

  void _syncTimeAndTransitions({required bool persistIfChanged}) {
    final effectiveDate = ShiftLogic.computeEffectiveDate(_now);
    final updated = ShiftLogic.applyMonthTransitionIfNeeded(_store, effectiveDate);
    if (!identical(updated, _store)) {
      _store = updated;
      if (persistIfChanged) {
        unawaited(widget.storage.save(_store));
      }
    }
  }

  Future<void> _ensureValidSelectedUserIfNeeded() async {
    if (!mounted || _isPromptingUser) return;

    final scheduleForIdentity = _store.activeSchedule ?? _store.upcomingSchedule;
    if (scheduleForIdentity == null || scheduleForIdentity.records.isEmpty) {
      return;
    }

    final currentName = _store.selectedUserName;
    final existsInSchedule = scheduleForIdentity.findByName(currentName) != null;
    if (currentName == null || currentName.isEmpty || !existsInSchedule) {
      await _promptUserSelection(
        schedule: scheduleForIdentity,
        title: 'Siapa nama Anda di jadwal ini?',
        allowDismiss: false,
      );
    }
  }

  Future<void> _promptUserSelection({
    required MonthlySchedule schedule,
    required String title,
    required bool allowDismiss,
  }) async {
    if (_isPromptingUser || !mounted) return;
    _isPromptingUser = true;
    try {
      final names = schedule.records.map((r) => r.name).toList(growable: false);
      final chosen = await UserPickerSheet.show(
        context,
        names: names,
        title: title,
        selectedName: _store.selectedUserName,
        allowDismiss: allowDismiss,
      );
      if (chosen != null && mounted) {
        final nextStore = _store.copyWith(selectedUserName: chosen);
        await widget.storage.save(nextStore);
        if (!mounted) return;
        setState(() {
          _store = nextStore;
        });
      }
    } finally {
      _isPromptingUser = false;
    }
  }

  Future<void> _openUpdateScheduleScreen() async {
    final outcome = await Navigator.of(context).push<PasteScheduleOutcome>(
      MaterialPageRoute(
        builder: (_) => const PasteScheduleScreen(isFirstRun: false),
      ),
    );
    if (outcome != null && mounted) {
      await _applyPasteOutcome(outcome);
    }
  }

  Future<void> _applyPasteOutcome(PasteScheduleOutcome outcome) async {
    var nextStore = switch (outcome.slot) {
      ScheduleTargetSlot.active => _store.copyWith(
          activeSchedule: outcome.schedule,
        ),
      ScheduleTargetSlot.upcoming => _store.copyWith(
          upcomingSchedule: outcome.schedule,
        ),
    };

    final latestNow = DateTime.now();
    final effectiveDate = ShiftLogic.computeEffectiveDate(latestNow);
    nextStore = ShiftLogic.applyMonthTransitionIfNeeded(nextStore, effectiveDate);

    await widget.storage.save(nextStore);
    if (!mounted) return;
    setState(() {
      _now = latestNow;
      _store = nextStore;
      if (outcome.slot == ScheduleTargetSlot.active) {
        _dayOffset = 0;
      }
    });

    final currentName = _store.selectedUserName;
    final missingInNewSchedule =
        outcome.schedule.findByName(currentName) == null;
    if (currentName == null || currentName.isEmpty || missingInNewSchedule) {
      final referenceSchedule = _store.activeSchedule ?? outcome.schedule;
      await _promptUserSelection(
        schedule: referenceSchedule,
        title: 'Siapa nama Anda di jadwal ini?',
        allowDismiss: false,
      );
    } else if (mounted) {
      final monthLabel = IndonesianDateFormatter.formatMonthYear(
        outcome.schedule.year,
        outcome.schedule.month,
      );
      final message = outcome.slot == ScheduleTargetSlot.upcoming
          ? 'Jadwal $monthLabel disimpan ke antrean (aktif tgl 1 pukul 07:00).'
          : 'Jadwal $monthLabel berhasil diperbarui.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  void _shiftDisplayedDay(int delta, int minOffset, int maxOffset) {
    final nextOffset = (_dayOffset + delta).clamp(minOffset, maxOffset);
    if (nextOffset != _dayOffset) {
      setState(() {
        _dayOffset = nextOffset;
      });
    }
  }

  void _resetToToday() {
    if (_dayOffset != 0) {
      setState(() {
        _dayOffset = 0;
      });
    }
  }

  Future<void> _openMonthlyCalendarSheet({
    required MonthlySchedule activeSchedule,
    required DateTime baseEffectiveDate,
    required DateTime displayedDate,
  }) async {
    final selectedDay = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => _MonthlyScheduleCalendarSheet(
        schedule: activeSchedule,
        activeUserName: _store.selectedUserName ?? '',
        todayDay: baseEffectiveDate.day,
        selectedDay: displayedDate.day,
      ),
    );

    if (selectedDay != null && mounted) {
      final targetOffset = selectedDay - baseEffectiveDate.day;
      if (targetOffset != _dayOffset) {
        setState(() {
          _dayOffset = targetOffset;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSchedule = _store.activeSchedule;
    final upcomingSchedule = _store.upcomingSchedule;

    if (activeSchedule == null && upcomingSchedule == null) {
      return PasteScheduleScreen(
        isFirstRun: true,
        onCompleted: _applyPasteOutcome,
      );
    }

    final baseEffectiveDate = ShiftLogic.computeEffectiveDate(_now);
    final isYesterday = ShiftLogic.isShowingYesterdayShift(_now);
    final hasValidActiveSchedule = activeSchedule != null &&
        !ShiftLogic.isActiveScheduleOutdated(activeSchedule, baseEffectiveDate);

    int clampedOffset = 0;
    int minOffset = 0;
    int maxOffset = 0;
    DateTime displayedDate = baseEffectiveDate;

    if (hasValidActiveSchedule) {
      final maxDays = activeSchedule.daysInMonth;
      minOffset = 1 - baseEffectiveDate.day;
      maxOffset = maxDays - baseEffectiveDate.day;
      clampedOffset = _dayOffset.clamp(minOffset, maxOffset);
      displayedDate = DateTime(
        baseEffectiveDate.year,
        baseEffectiveDate.month,
        baseEffectiveDate.day + clampedOffset,
      );
    }

    final evaluation = hasValidActiveSchedule
        ? _evaluateCurrentShift(activeSchedule, upcomingSchedule, displayedDate)
        : null;
    final isOutdated = evaluation == null;
    final identitySchedule = activeSchedule ?? upcomingSchedule!;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final headerAndStatusMaxHeight =
                (constraints.maxHeight * 0.58).clamp(220.0, 460.0);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: isOutdated
                        ? constraints.maxHeight
                        : headerAndStatusMaxHeight,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildZone1Header(
                          context: context,
                          identitySchedule: identitySchedule,
                          upcomingSchedule: upcomingSchedule,
                        ),
                        if (isOutdated) ...[
                          const SizedBox(height: 16),
                          _buildMissingMonthNotice(
                            context: context,
                            effectiveDate: baseEffectiveDate,
                          ),
                        ] else ...[
                          const SizedBox(height: 12),
                          _buildZone2ShiftCard(
                            context: context,
                            displayedDate: displayedDate,
                            isYesterday: isYesterday,
                            isCustomDate: clampedOffset != 0,
                            canGoPrevious: clampedOffset > minOffset,
                            canGoNext: clampedOffset < maxOffset,
                            onPreviousDay: () =>
                                _shiftDisplayedDay(-1, minOffset, maxOffset),
                            onNextDay: () =>
                                _shiftDisplayedDay(1, minOffset, maxOffset),
                            onOpenCalendar: () => _openMonthlyCalendarSheet(
                              activeSchedule: activeSchedule!,
                              baseEffectiveDate: baseEffectiveDate,
                              displayedDate: displayedDate,
                            ),
                            onResetToday: _resetToToday,
                            evaluation: evaluation,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (evaluation != null)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: _buildZone3ColleaguesOrStatus(
                        context: context,
                        evaluation: evaluation,
                        displayedDate: displayedDate,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  ShiftEvaluation _evaluateCurrentShift(
    MonthlySchedule activeSchedule,
    MonthlySchedule? upcomingSchedule,
    DateTime displayedDate,
  ) {
    final userName = _store.selectedUserName ?? '';
    return ShiftLogic.evaluateShift(
      schedule: activeSchedule,
      upcomingSchedule: upcomingSchedule,
      activeUserName: userName,
      effectiveDate: displayedDate,
    );
  }

  Widget _buildZone1Header({
    required BuildContext context,
    required MonthlySchedule identitySchedule,
    required MonthlySchedule? upcomingSchedule,
  }) {
    final theme = Theme.of(context);
    final displayName = (_store.selectedUserName?.trim().isNotEmpty ?? false)
        ? _store.selectedUserName!
        : 'Belum dipilih';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pengguna Aktif',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _promptUserSelection(
                        schedule: identitySchedule,
                        title: 'Ganti Pengguna',
                        allowDismiss: true,
                      ),
                      icon: const Icon(Icons.person_outline, size: 18),
                      label: const Text('Ganti Pengguna'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _openUpdateScheduleScreen,
                      icon: const Icon(Icons.content_paste, size: 18),
                      label: const Text('Update Jadwal'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (upcomingSchedule != null) ...[
          const SizedBox(height: 8),
          Material(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule,
                    size: 18,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jadwal bulan berikutnya (${IndonesianDateFormatter.formatMonthYear(upcomingSchedule.year, upcomingSchedule.month)}) tersimpan — aktif otomatis tgl 1 pukul 07:00',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildZone2ShiftCard({
    required BuildContext context,
    required DateTime displayedDate,
    required bool isYesterday,
    required bool isCustomDate,
    required bool canGoPrevious,
    required bool canGoNext,
    required VoidCallback onPreviousDay,
    required VoidCallback onNextDay,
    required VoidCallback onOpenCalendar,
    required VoidCallback onResetToday,
    required ShiftEvaluation evaluation,
  }) {
    final theme = Theme.of(context);
    final colors = _shiftCardColors(theme.colorScheme, evaluation);

    return Card(
      elevation: 0,
      color: colors.container,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: canGoPrevious ? onPreviousDay : null,
                  tooltip: 'Tanggal sebelumnya',
                  icon: const Icon(Icons.chevron_left),
                  color: colors.onContainer,
                  disabledColor: colors.onContainer.withValues(alpha: 0.3),
                ),
                Expanded(
                  child: Column(
                    children: [
                      InkWell(
                        onTap: onOpenCalendar,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  IndonesianDateFormatter.formatFullDate(
                                    displayedDate,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: colors.onContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.calendar_month_outlined,
                                size: 18,
                                color: colors.onContainer.withValues(alpha: 0.85),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!isCustomDate && isYesterday) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Menampilkan jadwal kemarin (pergantian shift pukul 07:00)',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onContainer.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                      if (isCustomDate) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: onResetToday,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.onContainer.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              'Kembali ke Hari Ini',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: canGoNext ? onNextDay : null,
                  tooltip: 'Tanggal berikutnya',
                  icon: const Icon(Icons.chevron_right),
                  color: colors.onContainer,
                  disabledColor: colors.onContainer.withValues(alpha: 0.3),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      evaluation.statusTitle,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.onContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (evaluation.normalizedCode.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.onContainer.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        evaluation.normalizedCode,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZone3ColleaguesOrStatus({
    required BuildContext context,
    required ShiftEvaluation evaluation,
    required DateTime displayedDate,
  }) {
    final theme = Theme.of(context);

    if (evaluation.kind == ShiftStatusKind.leave) {
      return Center(
        child: Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_available_outlined,
                  size: 48,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  evaluation.offOrLeaveMessage ?? evaluation.statusTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (evaluation.kind == ShiftStatusKind.unavailable) {
      return Center(
        child: Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Data shift untuk tanggal ini tidak tersedia.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final userIdentityKey =
        '${_store.selectedUserName}_${displayedDate.year}-${displayedDate.month}-${displayedDate.day}';

    if (evaluation.kind == ShiftStatusKind.offDay) {
      return ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 20),
        children: [
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.weekend_outlined,
                    size: 32,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      evaluation.offOrLeaveMessage ?? evaluation.statusTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (evaluation.offDayShiftGroups.isNotEmpty) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'Jadwal Rekan Hari Ini',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < evaluation.offDayShiftGroups.length; i++) ...[
              _buildAdjacentShiftAccordion(
                context: context,
                tileKey: PageStorageKey(
                  'offday_${evaluation.offDayShiftGroups[i].shiftLabel}_$userIdentityKey',
                ),
                title:
                    'Lihat Jadwal Shift ${evaluation.offDayShiftGroups[i].shiftLabel}',
                icon: Icons.schedule,
                info: evaluation.offDayShiftGroups[i],
              ),
              if (i < evaluation.offDayShiftGroups.length - 1)
                const SizedBox(height: 10),
            ],
          ],
        ],
      );
    }

    final colleagues = evaluation.colleagues;
    final previousShift = evaluation.previousShift;
    final nextShift = evaluation.nextShift;

    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 20),
      children: [
        if (previousShift != null) ...[
          _buildAdjacentShiftAccordion(
            context: context,
            tileKey: PageStorageKey('prev_shift_$userIdentityKey'),
            title: 'Lihat Shift Sebelumnya (${previousShift.shiftLabel})',
            icon: Icons.history,
            info: previousShift,
          ),
          const SizedBox(height: 12),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(
            'Rekan Satu Shift (${colleagues.length} orang)',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Divider(height: 1),
        if (colleagues.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Text(
              'Tidak ada rekan lain pada shift ini',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (var i = 0; i < colleagues.length; i++) ...[
            ListTile(
              dense: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 2,
              ),
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  '${i + 1}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              title: Text(
                colleagues[i],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (i < colleagues.length - 1) const Divider(height: 1),
          ],
        if (nextShift != null) ...[
          const SizedBox(height: 12),
          _buildAdjacentShiftAccordion(
            context: context,
            tileKey: PageStorageKey('next_shift_$userIdentityKey'),
            title: 'Lihat Shift Setelahnya (${nextShift.shiftLabel})',
            icon: Icons.update,
            info: nextShift,
          ),
        ],
      ],
    );
  }

  Widget _buildAdjacentShiftAccordion({
    required BuildContext context,
    required Key tileKey,
    required String title,
    required IconData icon,
    required AdjacentShiftInfo info,
  }) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: tileKey,
          initiallyExpanded: false,
          leading: Icon(icon, size: 20, color: theme.colorScheme.primary),
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: info.unavailableMessage == null
              ? Text(
                  '${info.names.length} orang',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (info.unavailableMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  info.unavailableMessage!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              )
            else if (info.names.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Tidak ada personil pada shift ini',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (var i = 0; i < info.names.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          info.names[i],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildMissingMonthNotice({
    required BuildContext context,
    required DateTime effectiveDate,
  }) {
    final theme = Theme.of(context);
    final monthLabel = IndonesianDateFormatter.formatMonthYear(
      effectiveDate.year,
      effectiveDate.month,
    );

    return Card(
      elevation: 0,
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 40,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(height: 12),
            Text(
              'Jadwal bulan $monthLabel belum diinput',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _openUpdateScheduleScreen,
              icon: const Icon(Icons.content_paste),
              label: const Text('Update Jadwal'),
            ),
          ],
        ),
      ),
    );
  }

  ({Color container, Color onContainer}) _shiftCardColors(
    ColorScheme scheme,
    ShiftEvaluation evaluation,
  ) {
    switch (evaluation.kind) {
      case ShiftStatusKind.working:
        return (
          container: scheme.primaryContainer,
          onContainer: scheme.onPrimaryContainer,
        );
      case ShiftStatusKind.offDay:
      case ShiftStatusKind.leave:
        return (
          container: scheme.tertiaryContainer,
          onContainer: scheme.onTertiaryContainer,
        );
      case ShiftStatusKind.unavailable:
        return (
          container: scheme.surfaceContainerHighest,
          onContainer: scheme.onSurface,
        );
    }
  }
}

class _MonthlyScheduleCalendarSheet extends StatelessWidget {
  const _MonthlyScheduleCalendarSheet({
    required this.schedule,
    required this.activeUserName,
    required this.todayDay,
    required this.selectedDay,
  });

  final MonthlySchedule schedule;
  final String activeUserName;
  final int todayDay;
  final int selectedDay;

  static const List<String> _dayHeaders = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final userRecord = schedule.findByName(activeUserName);
    final totalDays = schedule.daysInMonth;
    final firstWeekdayOffset = DateTime(schedule.year, schedule.month, 1).weekday - 1;
    final totalCells = firstWeekdayOffset + totalDays;
    final monthTitle = IndonesianDateFormatter.formatMonthYear(
      schedule.year,
      schedule.month,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      monthTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pilih tanggal untuk melihat jadwal & rekan shift',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: 'Tutup kalender',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: _dayHeaders
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: label == 'Min'
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (context, index) {
              if (index < firstWeekdayOffset) {
                return const SizedBox.shrink();
              }

              final day = index - firstWeekdayOffset + 1;
              final rawCode = userRecord?.shiftForDay(day)?.trim().toUpperCase() ?? '';
              final isSelected = day == selectedDay;
              final isToday = day == todayDay;
              final isOffOrLeave = rawCode == 'L' || rawCode == 'C';

              final Color cellBg;
              final Color dayTextColor;
              final Color badgeBg;
              final Color badgeTextColor;

              if (isSelected) {
                cellBg = scheme.primary;
                dayTextColor = scheme.onPrimary;
                badgeBg = scheme.onPrimary.withValues(alpha: 0.2);
                badgeTextColor = scheme.onPrimary;
              } else if (isOffOrLeave) {
                cellBg = scheme.tertiaryContainer.withValues(alpha: 0.65);
                dayTextColor = scheme.onTertiaryContainer;
                badgeBg = scheme.onTertiaryContainer.withValues(alpha: 0.12);
                badgeTextColor = scheme.onTertiaryContainer;
              } else {
                cellBg = scheme.surfaceContainerLow;
                dayTextColor = scheme.onSurface;
                badgeBg = scheme.primaryContainer;
                badgeTextColor = scheme.onPrimaryContainer;
              }

              return Material(
                color: cellBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: isToday && !isSelected
                      ? BorderSide(color: scheme.primary, width: 1.5)
                      : BorderSide.none,
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(day),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$day',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: dayTextColor,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: rawCode.isEmpty ? Colors.transparent : badgeBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              rawCode.isEmpty ? '-' : rawCode,
                              maxLines: 1,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: rawCode.isEmpty
                                    ? dayTextColor.withValues(alpha: 0.5)
                                    : badgeTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}