import 'package:dio/dio.dart';

/// Backend'ning yagona xato formati: {"code", "message", "details"}.
class ApiError implements Exception {
  ApiError(this.code, this.message, {this.details = const {}, this.statusCode});

  final String code;
  final String message;
  final Map<String, dynamic> details;
  final int? statusCode;

  factory ApiError.from(Object error) {
    if (error is ApiError) return error;
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['code'] is String) {
        return ApiError(
          data['code'] as String,
          (data['message'] as String?) ?? 'Xatolik yuz berdi.',
          details: (data['details'] is Map) ? Map<String, dynamic>.from(data['details'] as Map) : const {},
          statusCode: error.response?.statusCode,
        );
      }
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return ApiError('network', "Internet aloqasi yo'q yoki server javob bermayapti.");
      }
      return ApiError('server', 'Serverda xatolik (${error.response?.statusCode ?? '-'}).',
          statusCode: error.response?.statusCode);
    }
    return ApiError('unknown', 'Kutilmagan xatolik yuz berdi.');
  }

  @override
  String toString() => 'ApiError($code, $message)';
}
