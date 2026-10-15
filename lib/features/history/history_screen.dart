import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/theme.dart';
import '../../core/time.dart';
import '../../core/widgets/ui.dart';
import '../attendance/attendance.dart';
import '../attendance/attendance_repository.dart';
import '../profile/me_provider.dart';

/// Tarix: joriy oy ko'rsatkichlari, filtrlar va kunlar ro'yxati (oy chegaralari serverdan).
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _items = <Attendance>[];
  HistoryFilter _filter = HistoryFilter.all;
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    ref.invalidate(statsProvider);
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await ref.read(statsProvider.future);
      final page = await ref
          .read(attendanceRepositoryProvider)
          .history(page: _page + 1, filter: _filter, from: stats.dateFrom, to: stats.dateTo);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(page.items);
        _hasMore = page.hasMore;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectFilter(HistoryFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
    });
    _loadMore();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  Widget build(BuildContext context) {
    // Check-in / check-out'dan keyin (statsProvider yangilanadi) — ro'yxat ham qayta yuklanadi.
    ref.listen(statsProvider, (previous, next) {
      if (previous?.value != null && next.hasValue && !identical(previous!.value, next.value) && !_loading) {
        setState(() {
          _items.clear();
          _page = 0;
          _hasMore = true;
        });
        _loadMore();
      }
    });
    final stats = ref.watch(statsProvider).value;
    final branch = ref.watch(meProvider).value?.branch.name;
    return RefreshIndicator(
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 300) _loadMore();
          return false;
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (stats != null) _StatsCard(stats: stats),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'Barchasi${stats == null ? '' : ' (${stats.daysPresent})'}',
                    selected: _filter == HistoryFilter.all,
                    onTap: () => _selectFilter(HistoryFilter.all),
                  ),
                  _FilterChip(
                    label: "O'z vaqtida${stats == null ? '' : ' (${stats.onTime})'}",
                    selected: _filter == HistoryFilter.onTime,
                    onTap: () => _selectFilter(HistoryFilter.onTime),
                  ),
                  _FilterChip(
                    label: 'Kechikishlar${stats == null ? '' : ' (${stats.late})'}',
                    selected: _filter == HistoryFilter.late,
                    onTap: () => _selectFilter(HistoryFilter.late),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final record in _items) ...[_DayCard(record: record, branch: branch), const SizedBox(height: 12)],
            if (_error != null)
              ListTile(title: Text(_error!), trailing: TextButton(onPressed: _loadMore, child: const Text('Qayta'))),
            if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _error == null && _items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text("Bu oyda yozuvlar yo'q", style: TextStyle(color: AppColors.textMuted))),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});

  final MonthlyStats stats;

  @override
  Widget build(BuildContext context) {
    final total = stats.daysPresent;
    final onTimeShare = total == 0 ? 0.0 : stats.onTime / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primaryDark, AppColors.primary]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "OYLIK HISOBOT KO'RSATKICHI",
                  style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 0.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (stats.disciplinePercent != null)
                DecoratedBox(
                  decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(
                      '${stats.disciplinePercent}% intizom',
                      style: const TextStyle(color: Color(0xFF7CE3A6), fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$total ish kuni',
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: onTimeShare,
              minHeight: 8,
              backgroundColor: total == 0 ? Colors.white24 : const Color(0xFFE57373),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF7CE3A6)),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${stats.onTime} kun o\'z vaqtida • jami ${formatDuration(stats.workedMinutes)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatTile(label: "O'z vaqtida", value: '${stats.onTime} kun', dot: const Color(0xFF7CE3A6)),
              const SizedBox(width: 8),
              _StatTile(label: 'Kechikish', value: '${stats.late} marta', dot: const Color(0xFFFFB4B4)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.dot});

  final String label;
  final String value;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.text, fontWeight: FontWeight.w600),
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primary : const Color(0xFFE2E8F0))),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.record, required this.branch});

  final Attendance record;
  final String? branch;

  @override
  Widget build(BuildContext context) {
    final badge = switch (record) {
      Attendance(status: 'absent') => const StatusBadge('Kelmagan', tone: BadgeTone.danger),
      Attendance(checkInReview: 'rejected') => const StatusBadge('Rad etildi', tone: BadgeTone.danger),
      Attendance(checkInReview: 'pending') => const StatusBadge('Tasdiq kutilmoqda', tone: BadgeTone.warning),
      Attendance(status: 'missing_check_out') => const StatusBadge('Ketish qayd etilmagan', tone: BadgeTone.warning),
      Attendance(isLate: true) => StatusBadge('Kechikish +${_short(record.lateMinutes)}', tone: BadgeTone.danger),
      _ => const StatusBadge("O'z vaqtida"),
    };
    const label = TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600);
    const value = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    Text(formatDayMonth(record.date), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        formatWeekday(record.date),
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: badge),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Kirish', style: label),
                      Text(
                        formatTime(record.checkInAt),
                        style: value.copyWith(color: record.isLate ? AppColors.danger : AppColors.text),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Chiqish', style: label),
                      Text(record.checkOutAt == null ? '--:--' : formatTime(record.checkOutAt), style: value),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Umumiy', style: label),
                      Text(
                        record.workedMinutes == null ? '—' : formatDurationShort(record.workedMinutes!),
                        style: value.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.apartment_outlined, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(branch ?? '', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ),
              if (record.checkInDistanceM != null)
                Text(
                  'Radiusi: ${record.checkInDistanceM}m',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text),
                ),
            ],
          ),
          if (record.isLate) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.error_outline, size: 16, color: AppColors.danger),
                const SizedBox(width: 6),
                Text(
                  'Ish vaqtidan ${formatDuration(record.lateMinutes)} kech',
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Badge uchun ixcham: 18 → "18 daq", 70 → "1s 10d".
String _short(int minutes) => minutes < 60 ? '$minutes daq' : formatDurationShort(minutes);
