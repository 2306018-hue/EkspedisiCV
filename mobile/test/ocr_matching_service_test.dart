import 'package:flutter_test/flutter_test.dart';
import 'package:madi_jaya_ops/features/master_data/domain/master_entities.dart';
import 'package:madi_jaya_ops/features/ocr/domain/ocr_entities.dart';
import 'package:madi_jaya_ops/features/ocr/domain/ocr_matching_service.dart';

void main() {
  final sampleProducts = [
    const ProductEntity(
      id: 1,
      warehouseId: 2,
      code: 'PRD-01',
      name: 'Basreng Pedas Daun Jeruk 100g',
      pakPerBal: 20,
      defaultModalPak: 3500,
      defaultSellPricePak: 4500,
    ),
    const ProductEntity(
      id: 2,
      warehouseId: 2,
      code: 'PRD-02',
      name: 'Makaroni Bantet Keju 100g',
      pakPerBal: 20,
      defaultModalPak: 3200,
      defaultSellPricePak: 4000,
    ),
    const ProductEntity(
      id: 3,
      warehouseId: 1,
      code: 'PRD-03',
      name: 'Keripik Kaca Original 80g',
      pakPerBal: 25,
      defaultModalPak: 2800,
      defaultSellPricePak: 3500,
    ),
  ];

  group('OcrMatchingService Normalisasi & Levenshtein', () {
    test('menerapkan Unicode NFKC, full casefold, dan merapikan spasi', () {
      // Full-width "ＢＡＳＲＥＮＧ　　Pedas  ß"
      const raw = '  ＢＡＳＲＥＮＧ   Pedas\t\tß  ';
      expect(OcrMatchingService.normalize(raw), 'basreng pedas ss');
    });

    test('menghitung jarak Levenshtein pada karakter scalar Unicode dan truncate 2 desimal', () {
      expect(OcrMatchingService.levenshteinRunes('krupuk', 'kerupuk'), 1);
      // (1 - 1/7) * 100 = 85.714285... -> truncated 85.71
      expect(
        OcrMatchingService.similarityPercent('krupuk', 'kerupuk'),
        85.71,
      );
      expect(OcrMatchingService.similarityPercent('', 'basreng'), 0.0);
    });

    test('ambang pita warna Hijau (>=80), Kuning (50-<80), Merah (<50)', () {
      expect(OcrMatchingService.bandForScore(80.0), OcrConfidenceBand.green);
      expect(OcrMatchingService.bandForScore(79.99), OcrConfidenceBand.yellow);
      expect(OcrMatchingService.bandForScore(50.0), OcrConfidenceBand.yellow);
      expect(OcrMatchingService.bandForScore(49.99), OcrConfidenceBand.red);
    });

    test('membedakan Konfigurasi A (Exact), B (Levenshtein), dan C (Alias + Levenshtein)', () {
      final frozenAliases = <String, int>{'bsrg pds 100g': 1};
      const normalized = 'bsrg pds 100g';

      final configA = OcrMatchingService.matchNormalized(
        normalizedInput: normalized,
        candidates: sampleProducts,
        frozenWarehouseAliases: frozenAliases,
        config: OcrEvalConfig.exactOnly,
      );
      final configB = OcrMatchingService.matchNormalized(
        normalizedInput: normalized,
        candidates: sampleProducts,
        frozenWarehouseAliases: frozenAliases,
        config: OcrEvalConfig.levenshteinNoAlias,
      );
      final configC = OcrMatchingService.matchNormalized(
        normalizedInput: normalized,
        candidates: sampleProducts,
        frozenWarehouseAliases: frozenAliases,
        config: OcrEvalConfig.aliasThenLevenshtein,
      );

      expect(configA.productId, isNull);
      expect(configA.score, 0.0);

      expect(configB.matchedByAlias, isFalse);

      expect(configC.productId, 1);
      expect(configC.score, 100.0);
      expect(configC.matchedByAlias, isTrue);
      expect(configC.band, OcrConfidenceBand.green);
    });

    test('skor di bawah 50% mengembalikan matchedProductId = null (tidak menebak acak)', () {
      final result = OcrMatchingService.matchNormalized(
        normalizedInput: 'ongkos kirim truk garut',
        candidates: sampleProducts,
        frozenWarehouseAliases: const {},
        config: OcrEvalConfig.aliasThenLevenshtein,
      );

      expect(result.score, lessThan(50.0));
      expect(result.band, OcrConfidenceBand.red);
      expect(result.productId, isNull);
    });

    test('mem-parse teks nota multi-baris menjadi daftar verifikasi lengkap', () {
      const rawReceipt = '''
BSRG PDS 100G 3 Bal 3500
Makaroni Bantet Keju 100g 2 Bal 3200
''';
      final lines = OcrMatchingService.buildVerificationLines(
        rawOcrText: rawReceipt,
        products: sampleProducts,
        warehouseAliases: const {'bsrg pds 100g': 1},
        defaultVehicleId: 1,
      );

      expect(lines.length, 2);
      expect(lines[0].matchedProductId, 1);
      expect(lines[0].qty, 3);
      expect(lines[0].unit, 'Bal');
      expect(lines[0].unitCostPak, 3500);
      expect(lines[0].band, OcrConfidenceBand.green);

      expect(lines[1].matchedProductId, 2);
      expect(lines[1].qty, 2);
      expect(lines[1].band, OcrConfidenceBand.green);
    });
  });
}
