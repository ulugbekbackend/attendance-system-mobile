import 'dart:async';

import 'package:dio/dio.dart';

import '../config.dart';
import '../storage/token_storage.dart';

/// Dio klient: har so'rovga access token; 401 da bir marta refresh qilib qayta urinadi.
///
/// Token muddati telefon soati bilan tekshirilmaydi — faqat server javobi (401) asosida.
class ApiClient {
  ApiClient(this._tokens, {required this.onSessionExpired, Dio? dio})
      : dio = dio ??
            Dio(BaseOptions(
              baseUrl: '$baseUrl$apiPrefix',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 30),
            )) {
    // Refresh alohida Dio'da: navbatdagi interceptor ichidan o'sha Dio'ga so'rov yuborish deadlock beradi.
    _refreshDio = Dio(this.dio.options.copyWith());
    this.dio.interceptors.add(QueuedInterceptorsWrapper(
          onRequest: _attachToken,
          onError: _refreshOn401,
        ));
  }

  final Dio dio;
  late final Dio _refreshDio;
  final TokenStorage _tokens;
  final void Function() onSessionExpired;

  static const _skipAuth = 'skipAuth';
  static const _retried = 'retried';

  /// Login / refresh so'rovlari uchun: tokensiz.
  static Options noAuth() => Options(extra: {_skipAuth: true});

  Future<void> _attachToken(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra[_skipAuth] != true) {
      final access = await _tokens.access;
      if (access != null) options.headers['Authorization'] = 'Bearer $access';
    }
    handler.next(options);
  }

  Future<void> _refreshOn401(DioException error, ErrorInterceptorHandler handler) async {
    final request = error.requestOptions;
    final unauthorized = error.response?.statusCode == 401;
    if (!unauthorized || request.extra[_skipAuth] == true || request.extra[_retried] == true) {
      return handler.next(error);
    }
    final refreshed = await _refresh();
    if (!refreshed) {
      await _tokens.clear();
      onSessionExpired();
      return handler.next(error);
    }
    try {
      request.extra[_retried] = true;
      request.headers['Authorization'] = 'Bearer ${await _tokens.access}';
      handler.resolve(await dio.fetch(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<bool> _refresh() async {
    final refresh = await _tokens.refresh;
    if (refresh == null) return false;
    try {
      final response = await _refreshDio.post<Map<String, dynamic>>('/auth/refresh/', data: {'refresh': refresh});
      final data = response.data!;
      // Rotation: server yangi refresh ham qaytaradi.
      await _tokens.save(access: data['access'] as String, refresh: (data['refresh'] as String?) ?? refresh);
      return true;
    } on DioException {
      return false;
    }
  }
}
