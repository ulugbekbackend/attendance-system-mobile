import 'package:flutter_test/flutter_test.dart';
import 'package:attendance/features/camera/liveness.dart';

void main() {
  test('server harakat nomlari', () {
    expect(livenessActionFromApi('blink'), LivenessAction.blink);
    expect(livenessActionFromApi('turn_left'), LivenessAction.turnLeft);
    expect(livenessActionFromApi('turn_right'), LivenessAction.turnRight);
    expect(livenessActionFromApi('nod'), isNull);
  });

  test("ko'z: yumilib, keyin ochilsa bajarilgan", () {
    final tracker = LivenessTracker(LivenessAction.blink);

    expect(tracker.update(leftEyeOpen: 0.9, rightEyeOpen: 0.9), LivenessStep.waiting);
    expect(tracker.update(leftEyeOpen: 0.1, rightEyeOpen: 0.2), LivenessStep.returnToCenter);
    expect(tracker.update(leftEyeOpen: 0.95, rightEyeOpen: 0.9), LivenessStep.done);
  });

  test("ko'z: bitta ko'z yumilishi (ko'z qisish) hisoblanmaydi, ma'lumot yo'q bo'lsa o'zgarmaydi", () {
    final tracker = LivenessTracker(LivenessAction.blink);

    expect(tracker.update(leftEyeOpen: 0.1, rightEyeOpen: 0.9), LivenessStep.waiting);
    expect(tracker.update(), LivenessStep.waiting);
  });

  test('chapga burilish, keyin markazga qaytish', () {
    final tracker = LivenessTracker(LivenessAction.turnLeft);

    expect(tracker.update(yaw: 0), LivenessStep.waiting);
    expect(tracker.update(yaw: -30 * leftTurnSign), LivenessStep.waiting); // teskari tomon — hisoblanmaydi
    expect(tracker.update(yaw: 25 * leftTurnSign), LivenessStep.returnToCenter);
    expect(tracker.update(yaw: 15 * leftTurnSign), LivenessStep.returnToCenter);
    expect(tracker.update(yaw: 3), LivenessStep.done);
  });

  test("o'ngga burilish", () {
    final tracker = LivenessTracker(LivenessAction.turnRight);

    expect(tracker.update(yaw: 25 * leftTurnSign), LivenessStep.waiting);
    expect(tracker.update(yaw: -25 * leftTurnSign), LivenessStep.returnToCenter);
    expect(tracker.update(yaw: -2), LivenessStep.done);
  });

  test('reset', () {
    final tracker = LivenessTracker(LivenessAction.blink)
      ..update(leftEyeOpen: 0.1, rightEyeOpen: 0.1)
      ..reset();

    expect(tracker.step, LivenessStep.waiting);
  });
}
