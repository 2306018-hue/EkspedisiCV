import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'ocr_scanner_service.dart';

class MlKitOcrScannerService implements OcrScannerService {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<OcrScanResult?> scanWarehouseReceipt(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Foto Nota dengan Kamera'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih Foto Nota dari Galeri'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return null;

    final file = await _picker.pickImage(source: source, imageQuality: 85);
    if (file == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(file.path);
      final recognized = await recognizer.processImage(inputImage);
      return OcrScanResult(photoPath: file.path, rawText: recognized.text);
    } finally {
      await recognizer.close();
    }
  }
}

OcrScannerService createPlatformOcrScanner() => MlKitOcrScannerService();
