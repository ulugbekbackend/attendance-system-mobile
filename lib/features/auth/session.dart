import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/token_storage.dart';

enum SessionStatus { unknown, loggedOut, loggedIn }

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    ref.watch(tokenStorageProvider),
    onSessionExpired: () => ref.read(sessionProvider.notifier).expired(),
  );
});

final sessionProvider = NotifierProvider<SessionController, SessionStatus>(SessionController.new);

class SessionController extends Notifier<SessionStatus> {
  @override
  SessionStatus build() {
    _restore();
    return SessionStatus.unknown;
  }

  Future<void> _restore() async {
    final refresh = await ref.read(tokenStorageProvider).refresh;
    state = refresh == null ? SessionStatus.loggedOut : SessionStatus.loggedIn;
  }

  Future<void> loggedIn() async => state = SessionStatus.loggedIn;

  void expired() => state = SessionStatus.loggedOut;

  Future<void> logout() async {
    final tokens = ref.read(tokenStorageProvider);
    final refresh = await tokens.refresh;
    if (refresh != null) {
      try {
        await ref.read(apiClientProvider).dio.post('/auth/logout/', data: {'refresh': refresh});
      } on Exception {
        // Server'ga yetib bo'lmasa ham lokal sessiya tozalanadi.
      }
    }
    await tokens.clear();
    state = SessionStatus.loggedOut;
  }
}
