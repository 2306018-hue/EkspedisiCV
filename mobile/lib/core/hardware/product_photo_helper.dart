import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'product_photo_web.dart'
    if (dart.library.io) 'product_photo_io.dart' as impl;

enum ProductPhotoSource { camera, gallery }

class PickedProductPhoto {
  const PickedProductPhoto({
    required this.localPath,
    required this.filename,
  });

  final String localPath;
  final String filename;
}

Future<PickedProductPhoto?> pickAndCompressProductPhoto(
  BuildContext context, {
  ProductPhotoSource? source,
}) =>
    impl.pickAndCompressPhoto(context, source: source);

Widget buildLocalProductImage(
  String localPath, {
  BoxFit fit = BoxFit.cover,
  required Widget Function() fallback,
}) =>
    impl.buildLocalImage(localPath, fit: fit, fallback: fallback);

Future<MultipartFile?> createProductPhotoMultipart(String localPath) =>
    impl.buildPhotoMultipart(localPath);
