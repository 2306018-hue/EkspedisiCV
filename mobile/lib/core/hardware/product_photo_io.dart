import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'product_photo_helper.dart';

final ImagePicker _picker = ImagePicker();

Future<PickedProductPhoto?> pickAndCompressPhoto(
  BuildContext context, {
  ProductPhotoSource? source,
}) async {
  ImageSource? imgSource;
  if (source != null) {
    imgSource = source == ProductPhotoSource.camera
        ? ImageSource.camera
        : ImageSource.gallery;
  } else {
    imgSource = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Foto Produk dengan Kamera'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih Foto Produk dari Galeri'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }
  if (imgSource == null) return null;

  final XFile? file = await _picker.pickImage(
    source: imgSource,
    maxWidth: 600,
    maxHeight: 600,
    imageQuality: 75,
  );
  if (file == null) return null;

  final bytes = await file.readAsBytes();
  final dbDir = await getDatabasesPath();
  final photoDir = Directory(p.join(p.dirname(dbDir), 'product_photos'));
  if (!await photoDir.exists()) {
    await photoDir.create(recursive: true);
  }
  final ext = p.extension(file.name).isNotEmpty ? p.extension(file.name) : '.jpg';
  final targetPath = p.join(photoDir.path, 'prd_${const Uuid().v4()}$ext');
  await File(targetPath).writeAsBytes(bytes, flush: true);

  return PickedProductPhoto(
    localPath: targetPath,
    filename: p.basename(targetPath),
  );
}

Widget buildLocalImage(
  String localPath, {
  BoxFit fit = BoxFit.cover,
  required Widget Function() fallback,
}) {
  if (localPath.startsWith('data:image/') && localPath.contains(',')) {
    try {
      final bytes = base64Decode(localPath.split(',').last);
      return Image.memory(bytes, fit: fit, errorBuilder: (_, _, _) => fallback());
    } catch (_) {
      return fallback();
    }
  }
  return Image.file(
    File(localPath),
    fit: fit,
    errorBuilder: (_, _, _) => fallback(),
  );
}

Future<MultipartFile?> buildPhotoMultipart(String localPath) async {
  if (localPath.startsWith('data:image/') && localPath.contains(',')) {
    final bytes = base64Decode(localPath.split(',').last);
    return MultipartFile.fromBytes(bytes, filename: 'product_photo.jpg');
  }
  final f = File(localPath);
  if (await f.exists()) {
    return MultipartFile.fromFile(localPath, filename: p.basename(localPath));
  }
  return null;
}
