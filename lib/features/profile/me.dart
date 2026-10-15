import '../../core/time.dart';

class Branch {
  Branch({required this.name, required this.lat, required this.lng, required this.radiusM});

  factory Branch.fromJson(Map<String, dynamic> json) => Branch(
        name: json['name'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        radiusM: json['radius_m'] as int,
      );

  final String name;
  final double lat;
  final double lng;
  final int radiusM;
}

class Me {
  Me({
    required this.serverTime,
    required this.firstName,
    required this.lastName,
    required this.position,
    required this.employeeType,
    required this.branch,
    required this.shiftName,
    required this.todayStart,
    required this.todayEnd,
    required this.isEnrolled,
    required this.canEnroll,
    required this.hasConsent,
  });

  factory Me.fromJson(Map<String, dynamic> json) {
    final today = json['today_shift'] as Map<String, dynamic>?;
    return Me(
      serverTime: DateTime.parse(json['server_time'] as String),
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      position: json['position'] as String,
      employeeType: json['employee_type'] as String? ?? 'office',
      branch: Branch.fromJson(json['branch'] as Map<String, dynamic>),
      shiftName: (json['shift'] as Map<String, dynamic>)['name'] as String,
      todayStart: parseDateTime(today?['start']),
      todayEnd: parseDateTime(today?['end']),
      isEnrolled: json['is_enrolled'] as bool,
      canEnroll: json['can_enroll'] as bool,
      hasConsent: json['has_consent'] as bool,
    );
  }

  final DateTime serverTime;
  final String firstName;
  final String lastName;
  final String position;
  final String employeeType; // office | collector
  final Branch branch;
  final String shiftName;
  final DateTime? todayStart;
  final DateTime? todayEnd;
  final bool isEnrolled;
  final bool canEnroll;
  final bool hasConsent;

  String get fullName => '$firstName $lastName'.trim();

  /// Undiruvchi ofisdan tashqarida ham qayd eta oladi (shartnoma raqami bilan, tekshiruvchi tasdiqlaydi).
  bool get isCollector => employeeType == 'collector';
}
