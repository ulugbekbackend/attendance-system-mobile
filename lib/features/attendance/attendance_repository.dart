import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/device/location.dart';
import '../auth/session.dart';
import 'attendance.dart';

final attendanceRepositoryProvider = Provider((ref) => AttendanceRepository(ref));

final todayProvider = FutureProvider<Today>((ref) => ref.read(attendanceRepositoryProvider).today());

/// Joriy oy ko'rsatkichlari (oy server vaqti bo'yicha).
final statsProvider = FutureProvider<MonthlyStats>((ref) => ref.read(attendanceRepositoryProvider).stats());

enum HistoryFilter { all, onTime, late }

class AttendanceRepository {
  AttendanceRepository(this._ref);

  final Ref _ref;

  Dio get _dio => _ref.read(apiClientProvider).dio;

  Future<Today> today() => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('/attendance/today/');
        return Today.fromJson(response.data!);
      });

  /// Sana oralig'i server bergan qiymatlardan (oylik statistika) — telefon soatiga bog'liq emas.
  Future<({List<Attendance> items, bool hasMore})> history({
    int page = 1,
    HistoryFilter filter = HistoryFilter.all,
    String? from,
    String? to,
  }) =>
      _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('/attendance/history/', queryParameters: {
          'page': page,
          'from': ?from,
          'to': ?to,
          if (filter == HistoryFilter.onTime) 'filter': 'on_time',
          if (filter == HistoryFilter.late) 'filter': 'late',
        });
        final data = response.data!;
        final items = (data['results'] as List).map((e) => Attendance.fromJson(e as Map<String, dynamic>)).toList();
        return (items: items, hasMore: data['next'] != null);
      });

  Future<MonthlyStats> stats() => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('/attendance/stats/');
        return MonthlyStats.fromJson(response.data!);
      });

  /// Kamerani ochishdan oldin: bir martalik nonce va server tanlagan harakat (90 s yashaydi).
  Future<({String nonce, String action})> challenge() => _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>('/attendance/challenge/');
        return (nonce: response.data!['nonce'] as String, action: response.data!['challenge'] as String);
      });

  /// Harakat bajarilib rasm olingach: nonce + bajarilgan harakat bilan yuboriladi.
  /// Vaqt yuborilmaydi — server o'z vaqtini yozadi.
  Future<CheckResult> check(
    CheckKind kind,
    Uint8List photo,
    LocationData location, {
    required String nonce,
    required String action,
    String contractNumber = '',
  }) async {
    try {
      final form = FormData.fromMap({
        ...location.toForm(),
        'nonce': nonce,
        'challenge': action,
        if (contractNumber.isNotEmpty) 'contract_number': contractNumber,
        'photo': MultipartFile.fromBytes(photo, filename: 'selfie.jpg', contentType: DioMediaType('image', 'jpeg')),
      });
      final path = kind == CheckKind.checkIn ? '/attendance/check-in/' : '/attendance/check-out/';
      final response = await _dio.post<Map<String, dynamic>>(path, data: form);
      final data = response.data!;
      return CheckResult(
        success: true,
        code: data['code'] as String? ?? 'ok',
        message: data['message'] as String,
        kind: kind,
        attendance: Attendance.fromJson(data['attendance'] as Map<String, dynamic>),
        accuracyM: location.accuracy,
      );
    } on Exception catch (error) {
      final apiError = ApiError.from(error);
      return CheckResult(
        success: false,
        code: apiError.code,
        message: apiError.message,
        kind: kind,
        details: apiError.details,
        accuracyM: location.accuracy,
      );
    }
  }

  Future<({int version, String text})> consentText() => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('/consent/');
        return (version: response.data!['version'] as int, text: response.data!['text'] as String);
      });

  Future<void> giveConsent(int version) => _guard(() => _dio.post('/me/consent/', data: {'version': version}));

  Future<void> enroll(List<Uint8List> photos, LocationData location) => _guard(() {
        final form = FormData.fromMap(location.toForm());
        // Django `request.FILES.getlist("photos")` — bir xil kalit bilan takrorlanadi.
        for (final (i, photo) in photos.indexed) {
          form.files.add(MapEntry(
            'photos',
            MultipartFile.fromBytes(photo, filename: 'enroll_$i.jpg', contentType: DioMediaType('image', 'jpeg')),
          ));
        }
        return _dio.post('/faces/enroll/', data: form);
      });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Exception catch (error) {
      throw ApiError.from(error);
    }
  }
}
