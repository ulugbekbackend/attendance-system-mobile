import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import 'session.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository(ref));

class AuthRepository {
  AuthRepository(this._ref);

  final Ref _ref;

  Future<void> login({required String phone, required String password}) async {
    try {
      final response = await _ref.read(apiClientProvider).dio.post<Map<String, dynamic>>(
            '/auth/login/',
            data: {'phone': phone, 'password': password},
            options: ApiClient.noAuth(),
          );
      final data = response.data!;
      await _ref.read(tokenStorageProvider).save(access: data['access'] as String, refresh: data['refresh'] as String);
      await _ref.read(sessionProvider.notifier).loggedIn();
    } on Exception catch (error) {
      throw ApiError.from(error);
    }
  }
}
