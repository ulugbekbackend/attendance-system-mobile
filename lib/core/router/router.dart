import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/attendance.dart';
import '../../features/attendance/home_screen.dart';
import '../../features/attendance/result_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/session.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/consent/consent_screen.dart';
import '../../features/enroll/enroll_screen.dart';
import '../../features/history/history_screen.dart';
import '../../features/profile/me.dart';
import '../../features/profile/me_provider.dart';

/// Yo'naltirish qoidasi: kirmagan → login; rozilik yo'q → rozilik; yuz yo'q → enroll; aks holda bosh sahifa.
String? resolveRedirect({
  required SessionStatus session,
  required AsyncValue<Me> me,
  required String location,
}) {
  if (session == SessionStatus.unknown) return location == '/splash' ? null : '/splash';
  if (session == SessionStatus.loggedOut) return location == '/login' ? null : '/login';

  final profile = me.value;
  if (profile == null) return location == '/splash' ? null : '/splash';

  final String? gate = !profile.hasConsent
      ? '/consent'
      : !profile.isEnrolled
          ? '/enroll'
          : null;
  if (gate != null) return location == gate ? null : gate;

  const entry = {'/splash', '/login', '/consent', '/enroll'};
  return entry.contains(location) ? '/home' : null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(sessionProvider, (_, _) => refresh.value++)
    ..listen(meProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => resolveRedirect(
      session: ref.read(sessionProvider),
      me: ref.read(meProvider),
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/consent', builder: (_, _) => const ConsentScreen()),
      GoRoute(path: '/enroll', builder: (_, _) => const EnrollScreen()),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/history', builder: (_, _) => const HistoryScreen()),
      GoRoute(path: '/result', builder: (_, state) => ResultScreen(result: state.extra! as CheckResult)),
    ],
  );
});
