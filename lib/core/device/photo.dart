import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Yuborishdan oldin siqish: kalta tomoni ~960 px (uzun tomoni ~1280), JPEG 85%.
/// EXIF burilishi piksellarga qo'llanadi va EXIF olib tashlanadi (GPS va qurilma ma'lumoti ketmaydi).
Future<Uint8List> compressPhoto(Uint8List original) => FlutterImageCompress.compressWithList(
      original,
      minWidth: 960,
      minHeight: 960,
      quality: 85,
      autoCorrectionAngle: true,
      keepExif: false,
    );
