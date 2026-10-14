import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/time.dart';
import '../attendance/attendance.dart';
import '../attendance/attendance_repository.dart';

/// Xodimning o'z davomat tarixi (oxirgi 30 kun, sahifalab).
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _items = <Attendance>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(attendanceRepositoryProvider).history(page: _page + 1);
      setState(() {
        _page++;
        _items.addAll(page.items);
        _hasMore = page.hasMore;
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Davomat tarixi')),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 200) _loadMore();
          return false;
        },
        child: ListView.separated(
          itemCount: _items.length + 1,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            if (index < _items.length) return _HistoryTile(record: _items[index]);
            if (_error != null) {
              return ListTile(title: Text(_error!), trailing: TextButton(onPressed: _loadMore, child: const Text('Qayta')));
            }
            if (_loading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            if (_items.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text("Yozuvlar yo'q")));
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.record});

  final Attendance record;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    final notes = <String>[
      if (record.status == 'absent') 'Kelmagan',
      if (record.status == 'missing_check_out') 'Ketish qayd etilmagan',
      if (record.isLate) '${formatDuration(record.lateMinutes)} kechikdi',
      if (record.leftEarly) '${formatDuration(record.earlyLeaveMinutes)} erta ketdi',
    ];
    return ListTile(
      title: Text(formatDate(record.date)),
      subtitle: notes.isEmpty ? null : Text(notes.join(' · '), style: TextStyle(color: error)),
      trailing: Text(
        '${formatTime(record.checkInAt)} – ${formatTime(record.checkOutAt)}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
