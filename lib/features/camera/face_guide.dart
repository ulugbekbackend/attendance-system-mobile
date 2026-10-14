import 'dart:ui';

/// Kadrdagi yuz holati: ramka rangi va ko'rsatma shunga qarab o'zgaradi.
enum FaceGuide { searching, noFace, multipleFaces, tooFar, tooClose, offCenter, ready }

extension FaceGuideText on FaceGuide {
  String get message => switch (this) {
        FaceGuide.searching => 'Yuz qidirilmoqda...',
        FaceGuide.noFace => 'Yuzingizni ramka ichiga joylang',
        FaceGuide.multipleFaces => "Kadrda faqat o'zingiz bo'ling",
        FaceGuide.tooFar => 'Yaqinroq keling',
        FaceGuide.tooClose => 'Biroz uzoqroq tuting',
        FaceGuide.offCenter => "Yuzni ramka markaziga to'g'rilang",
        FaceGuide.ready => 'Tayyor — rasmga oling',
      };
}

/// Yuz o'lchami va joylashuvi bo'yicha qaror (tik holatdagi kadr koordinatalarida, 0..1).
///
/// Ramka (ellips) ekran kengligining ~70% ini egallaydi; yuz kengligi kadrning 30–80% ida
/// va markazga yaqin bo'lsa — tayyor. Old kamera ko'zgu tasviri gorizontal markazlashga ta'sir qilmaydi.
FaceGuide evaluateFaces(List<Rect> faces, Size imageSize) {
  if (faces.isEmpty) return FaceGuide.noFace;
  if (faces.length > 1) return FaceGuide.multipleFaces;
  final face = faces.single;
  final widthRatio = face.width / imageSize.width;
  if (widthRatio < 0.30) return FaceGuide.tooFar;
  if (widthRatio > 0.80) return FaceGuide.tooClose;
  final dx = (face.center.dx / imageSize.width - 0.5).abs();
  final dy = (face.center.dy / imageSize.height - 0.45).abs();
  if (dx > 0.15 || dy > 0.18) return FaceGuide.offCenter;
  return FaceGuide.ready;
}
