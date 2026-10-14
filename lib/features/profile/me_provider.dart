import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../auth/session.dart';
import 'me.dart';

/// Joriy xodim profili. Rozilik / enroll'dan keyin `ref.invalidate(meProvider)`.
final meProvider = FutureProvider<Me>((ref) async {
  final status = ref.watch(sessionProvider);
  if (status != SessionStatus.loggedIn) throw ApiError('not_authenticated', 'Tizimga kiring.');
  try {
    final response = await ref.read(apiClientProvider).dio.get<Map<String, dynamic>>('/me/');
    return Me.fromJson(response.data!);
  } on Exception catch (error) {
    throw ApiError.from(error);
  }
});
