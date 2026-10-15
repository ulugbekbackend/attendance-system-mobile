import '../../core/time.dart';

enum CheckKind { checkIn, checkOut }

class Attendance {
  Attendance({
    required this.id,
    required this.date,
    required this.status,
    required this.checkInAt,
    required this.checkInStatus,
    required this.lateMinutes,
    required this.checkOutAt,
    required this.checkOutStatus,
    required this.earlyLeaveMinutes,
    required this.overtimeMinutes,
    this.checkInDistanceM,
    this.checkOutDistanceM,
    this.workedMinutes,
    this.checkInReview = '',
    this.checkOutReview = '',
  });

  factory Attendance.fromJson(Map<String, dynamic> json) => Attendance(
        id: json['id'] as int,
        date: DateTime.parse(json['date'] as String),
        status: json['status'] as String,
        checkInAt: parseDateTime(json['check_in_at']),
        checkInStatus: json['check_in_status'] as String?,
        lateMinutes: json['late_minutes'] as int,
        checkOutAt: parseDateTime(json['check_out_at']),
        checkOutStatus: json['check_out_status'] as String?,
        earlyLeaveMinutes: json['early_leave_minutes'] as int,
        overtimeMinutes: json['overtime_minutes'] as int,
        checkInDistanceM: json['check_in_distance_m'] as int?,
        checkOutDistanceM: json['check_out_distance_m'] as int?,
        workedMinutes: json['worked_minutes'] as int?,
        checkInReview: json['check_in_review'] as String? ?? '',
        checkOutReview: json['check_out_review'] as String? ?? '',
      );

  final int id;
  final DateTime date;
  final String status;
  final DateTime? checkInAt;
  final String? checkInStatus;
  final int lateMinutes;
  final DateTime? checkOutAt;
  final String? checkOutStatus;
  final int earlyLeaveMinutes;
  final int overtimeMinutes;
  final int? checkInDistanceM;
  final int? checkOutDistanceM;
  final int? workedMinutes;
  // Ofisdan tashqari qayd (undiruvchi): '' — ofisda, pending | approved | rejected — tekshiruvchi qarori.
  final String checkInReview;
  final String checkOutReview;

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
  CheckResult({
    required this.success,
    required this.code,
    required this.message,
    required this.kind,
    this.attendance,
    this.details = const {},
    this.accuracyM,
  });

  final bool success;
  final String code;
  final String message;
  final CheckKind kind;
  final Attendance? attendance;
  final Map<String, dynamic> details;
  final double? accuracyM; // telefon GPS aniqligi (natija ekrani uchun)

  bool get isCheckIn => kind == CheckKind.checkIn;

  /// Undiruvchi ofisdan tashqarida qayd etdi — tekshiruvchi tasdiqlashi kutilmoqda.
  bool get pendingReview => code == 'pending_review';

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
    'contract_number_required',
  };

  bool get canRetry => !success && retryableCodes.contains(code);
}

/// Oylik ko'rsatkichlar (`attendance/stats/`).
class MonthlyStats {
  MonthlyStats({
    required this.dateFrom,
    required this.dateTo,
    required this.daysPresent,
    required this.onTime,
    required this.late,
    required this.workedMinutes,
    required this.disciplinePercent,
  });

  factory MonthlyStats.fromJson(Map<String, dynamic> json) => MonthlyStats(
        dateFrom: json['date_from'] as String,
        dateTo: json['date_to'] as String,
        daysPresent: json['days_present'] as int,
        onTime: json['on_time'] as int,
        late: json['late'] as int,
        workedMinutes: json['worked_minutes'] as int,
        disciplinePercent: json['discipline_percent'] as int?,
      );

  final String dateFrom;
  final String dateTo;
  final int daysPresent;
  final int onTime;
  final int late;
  final int workedMinutes;
  final int? disciplinePercent;
}
