import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:attendance/features/camera/face_guide.dart';

void main() {
  const image = Size(720, 1280);
  Rect face({double left = 160, double top = 300, double size = 400}) => Rect.fromLTWH(left, top, size, size);

  test('yuz ramka markazida va yetarli kattalikda — tayyor', () {
    expect(evaluateFaces([face()], image), FaceGuide.ready);
  });

  test('yuz yo\'q yoki bir nechta', () {
    expect(evaluateFaces([], image), FaceGuide.noFace);
    expect(evaluateFaces([face(), face(left: 0)], image), FaceGuide.multipleFaces);
  });

  test('uzoq va yaqin', () {
    expect(evaluateFaces([face(size: 150, left: 285)], image), FaceGuide.tooFar);
    expect(evaluateFaces([face(size: 650, left: 35)], image), FaceGuide.tooClose);
  });

  test('markazdan chetda', () {
    expect(evaluateFaces([face(left: 0)], image), FaceGuide.offCenter);
    expect(evaluateFaces([face(top: 0)], image), FaceGuide.offCenter);
  });
}
