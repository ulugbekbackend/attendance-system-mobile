import '../../core/time.dart';

class Attendance {
  Attendance({
    required this.date,
    required this.status,
    required this.checkInAt,
    required this.checkInStatus,
    required this.lateMinutes,
    required this.checkOutAt,
    required this.checkOutStatus,
    required this.earlyLeaveMinutes,
    required this.overtimeMinutes,
  });

  factory Attendance.fromJson(Map<String, dynamic> json) => Attendance(
        date: DateTime.parse(json['date'] as String),
        status: json['status'] as String,
        checkInAt: parseDateTime(json['check_in_at']),
        checkInStatus: json['check_in_status'] as String?,
        lateMinutes: json['late_minutes'] as int,
        checkOutAt: parseDateTime(json['check_out_at']),
        checkOutStatus: json['check_out_status'] as String?,
        earlyLeaveMinutes: json['early_leave_minutes'] as int,
        overtimeMinutes: json['overtime_minutes'] as int,
      );

  final DateTime date;
  final String status;
  final DateTime? checkInAt;
  final String? checkInStatus;
  final int lateMinutes;
  final DateTime? checkOutAt;
  final String? checkOutStatus;
  final int earlyLeaveMinutes;
  final int overtimeMinutes;

  bool get isLate => checkInStatus == 'late';
  bool get leftEarly => checkOutStatus == 'early_leave';
}

class Today {
  Today({required this.serverTime, required this.shiftStart, required this.shiftEnd, required this.attendance});

  factory Today.fromJson(Map<String, dynamic> json) => Today(
        serverTime: DateTime.parse(json['server_time'] as String),
        shiftStart: parseDateTime(json['shift_start']),
        shiftEnd: parseDateTime(json['shift_end']),
        attendance: json['attendance'] == null
            ? null
            : Attendance.fromJson(json['attendance'] as Map<String, dynamic>),
      );

  final DateTime serverTime;
  final DateTime? shiftStart;
  final DateTime? shiftEnd;
  final Attendance? attendance;

  bool get isWorkDay => shiftStart != null;
  bool get canCheckIn => isWorkDay && attendance?.checkInAt == null;
  bool get canCheckOut => attendance?.checkInAt != null;
}

/// Check-in / check-out natijasi (muvaffaqiyatli yoki rad etilgan).
class CheckResult {
  CheckResult({required this.success, required this.code, required this.message, this.attendance});

  final bool success;
  final String code;
  final String message;
  final Attendance? attendance;

  /// Xodim darhol qayta urinib ko'rishi mumkin bo'lgan holatlar.
  static const retryableCodes = {
    'network',
    'server',
    'no_face',
    'multiple_faces',
    'face_too_small',
    'low_quality',
    'invalid_image',
    'face_mismatch',
    'low_accuracy',
    'invalid_nonce',
    'face_service_error',
    'out_of_range',
  };

  bool get canRetry => !success && retryableCodes.contains(code);
}
