import 'package:dio/dio.dart';

import 'ocr_multipart_web.dart'
    if (dart.library.io) 'ocr_multipart_io.dart' as impl;

Future<MultipartFile> createOcrPhotoMultipart(String photoPath) =>
    impl.buildOcrMultipart(photoPath);
