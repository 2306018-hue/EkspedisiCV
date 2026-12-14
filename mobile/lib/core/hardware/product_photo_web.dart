import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'product_photo_helper.dart';

final ImagePicker _picker = ImagePicker();

Future<PickedProductPhoto?> pickAndCompressPhoto(
  BuildContext context, {
  ProductPhotoSource? source,
}) async {
  final XFile? file = await _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 600,
    maxHeight: 600,
    imageQuality: 75,
  );
  if (file == null) return null;

  final bytes = await file.readAsBytes();
  final b64 = base64Encode(bytes);
  final lower = file.name.toLowerCase();
  final mime = lower.endsWith('.png')
      ? 'image/png'
      : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');

  return PickedProductPhoto(
    localPath: 'data:$mime;base64,$b64',
    filename: file.name,
  );
}

Widget buildLocalImage(
  String localPath, {
  BoxFit fit = BoxFit.cover,
  required Widget Function() fallback,
}) {
  if (localPath.startsWith('data:image/') && localPath.contains(',')) {
    try {
      final b64 = localPath.split(',').last;
      final Uint8List bytes = base64Decode(b64);
      return Image.memory(
        bytes,
        fit: fit,
        errorBuilder: (_, _, _) => fallback(),
      );
    } catch (_) {
      return fallback();
    }
  }
  return fallback();
}

Future<MultipartFile?> buildPhotoMultipart(String localPath) async {
  if (localPath.startsWith('data:image/') && localPath.contains(',')) {
    final b64 = localPath.split(',').last;
    final bytes = base64Decode(b64);
    final ext = localPath.contains('image/png') ? 'png' : 'jpg';
    return MultipartFile.fromBytes(bytes, filename: 'product_photo.$ext');
  }
  return null;
}
