import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../core/widgets/ui.dart';
import 'attendance/home_screen.dart';
import 'auth/session.dart';
import 'history/history_screen.dart';
import 'profile/me_provider.dart';

/// Asosiy oyna: yuqorida brend + profil, pastda navigatsiya (Bosh sahifa / Tarix).
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late int _tab = widget.initialTab;

  @override
  void didUpdateWidget(MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) _tab = widget.initialTab;
  }

  Future<void> _profileMenu() async {
    final me = ref.read(meProvider).value;
    final logout = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (me != null)
              ListTile(
                leading: InitialsAvatar(name: me.fullName),
                title: Text(me.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([me.position, me.branch.name].where((s) => s.isNotEmpty).join(' • ')),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.danger),
              title: const Text('Chiqish', style: TextStyle(color: AppColors.danger)),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (logout == true) await ref.read(sessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const AppLogo(size: 36),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Attendance',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary),
                ),
                Text(
                  _tab == 0 ? 'Bosh sahifa' : 'Tarix',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _profileMenu,
              child: InitialsAvatar(name: me?.fullName ?? '?'),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: const [HomeScreen(), HistoryScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Bosh sahifa'),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Tarix',
          ),
        ],
      ),
    );
  }
}
