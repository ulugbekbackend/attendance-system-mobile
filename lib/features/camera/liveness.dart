/// Tasodifiy harakat (liveness challenge): server tanlaydi, kamerada ML Kit bilan tekshiriladi.
///
/// Oqim: harakat bajariladi → yuz yana to'g'ri qaraydi → avtomatik rasmga olinadi (serverga to'g'ri qaragan rasm ketadi).
enum LivenessAction { blink, turnLeft, turnRight }

LivenessAction? livenessActionFromApi(String value) => switch (value) {
      'blink' => LivenessAction.blink,
      'turn_left' => LivenessAction.turnLeft,
      'turn_right' => LivenessAction.turnRight,
      _ => null,
    };

extension LivenessActionText on LivenessAction {
  String get instruction => switch (this) {
        LivenessAction.blink => "Ko'zingizni yumib oching",
        LivenessAction.turnLeft => 'Boshingizni chapga buring',
        LivenessAction.turnRight => "Boshingizni o'ngga buring",
      };
}

enum LivenessStep { waiting, returnToCenter, done }

/// ML Kit `headEulerAngleY` belgisi: musbat qiymat — foydalanuvchi boshini O'Z chap tomoniga burgan.
/// Old kamerada telefonda tasdiqlangan (2026-10-14). Boshqa qurilmada teskari chiqsa — shu konstanta -1.
const double leftTurnSign = 1;

const double _eyesClosed = 0.3;
const double _eyesOpen = 0.7;
const double _turned = 20;
const double _centered = 10;

/// Har kadrdagi yuz ko'rsatkichlari bo'yicha harakat bajarilganini kuzatadi.
class LivenessTracker {
  LivenessTracker(this.action);

  final LivenessAction action;
  LivenessStep step = LivenessStep.waiting;

  LivenessStep update({double? leftEyeOpen, double? rightEyeOpen, double? yaw}) {
    switch (action) {
      case LivenessAction.blink:
        if (leftEyeOpen == null || rightEyeOpen == null) return step;
        final closed = leftEyeOpen < _eyesClosed && rightEyeOpen < _eyesClosed;
        final open = leftEyeOpen > _eyesOpen && rightEyeOpen > _eyesOpen;
        if (step == LivenessStep.waiting && closed) step = LivenessStep.returnToCenter;
        if (step == LivenessStep.returnToCenter && open) step = LivenessStep.done;
      case LivenessAction.turnLeft || LivenessAction.turnRight:
        if (yaw == null) return step;
        final towardLeft = yaw * leftTurnSign;
        final turned = action == LivenessAction.turnLeft ? towardLeft > _turned : towardLeft < -_turned;
        if (step == LivenessStep.waiting && turned) step = LivenessStep.returnToCenter;
        if (step == LivenessStep.returnToCenter && yaw.abs() < _centered) step = LivenessStep.done;
    }
    return step;
  }

  void reset() => step = LivenessStep.waiting;
}
