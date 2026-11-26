import 'dart:math' as math;

import 'package:unorm_dart/unorm_dart.dart' as unorm;
import 'package:uuid/uuid.dart';

import '../../master_data/domain/master_entities.dart';
import 'ocr_entities.dart';

class ParsedReceiptLine {
  const ParsedReceiptLine({
    required this.rawText,
    required this.rawName,
    required this.qty,
    required this.unit,
    required this.unitPricePak,
  });

  final String rawText;
  final String rawName;
  final int qty;
  final String unit;
  final int unitPricePak;
}

/// Pure domain matching pipeline following @ocr-module:
/// 1. Preserve raw text
/// 2. Unicode NFKC + full casefold + collapse whitespace
/// 3. Exact per-warehouse alias lookup (100.00%)
/// 4. Levenshtein distance on Unicode scalar characters (Runes), truncated 2 decimals
/// 5. Confidence bands: Green (>=80), Yellow (50-<80), Red (<50)
abstract final class OcrMatchingService {
  static String normalize(String raw) {
    final nfkc = unorm.nfkc(raw);
    final casefolded = nfkc.toLowerCase().replaceAll('ß', 'ss');
    return casefolded.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Edit distance using Unicode scalar characters (cost = 1).
  static int levenshteinRunes(String a, String b) {
    final rA = a.runes.toList();
    final rB = b.runes.toList();
    if (rA.isEmpty) return rB.length;
    if (rB.isEmpty) return rA.length;

    var prev = List<int>.generate(rB.length + 1, (j) => j);
    var curr = List<int>.filled(rB.length + 1, 0);

    for (var i = 1; i <= rA.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= rB.length; j++) {
        final cost = rA[i - 1] == rB[j - 1] ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      final temp = prev;
      prev = curr;
      curr = temp;
    }
    return prev[rB.length];
  }

  /// Similarity(a, b) = (1 - d(a, b) / max(|a|, |b|)) * 100%, truncated to 2 decimals.
  static double similarityPercent(String a, String b) {
    final rA = a.runes.length;
    final rB = b.runes.length;
    final maxLen = math.max(rA, rB);
    if (rA == 0 || rB == 0 || maxLen == 0) return 0.0;

    final dist = levenshteinRunes(a, b);
    final raw = (1.0 - (dist / maxLen)) * 100.0;
    if (raw <= 0) return 0.0;
    return (raw * 100).truncateToDouble() / 100.0;
  }

  static OcrConfidenceBand bandForScore(double score) {
    if (score >= 80.0) return OcrConfidenceBand.green;
    if (score >= 50.0) return OcrConfidenceBand.yellow;
    return OcrConfidenceBand.red;
  }

  static List<ParsedReceiptLine> parseReceiptLines(String rawOcrText) {
    final lines = rawOcrText.split(RegExp(r'\r?\n'));
    final parsed = <ParsedReceiptLine>[];

    final qtyUnitRegex = RegExp(
      r'\b(\d+)\s*(bal|dus|pak|pcs|bks)\b',
      caseSensitive: false,
    );
    final priceRegex = RegExp(r'(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{4,7})\b',
        caseSensitive: false);

    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      var qty = 1;
      var unit = 'Bal';
      var working = trimmed;

      final qtyMatch = qtyUnitRegex.firstMatch(working);
      if (qtyMatch != null) {
        qty = int.tryParse(qtyMatch.group(1) ?? '1') ?? 1;
        final unitRaw = (qtyMatch.group(2) ?? 'bal').toLowerCase();
        unit = switch (unitRaw) {
          'dus' => 'Dus',
          'pak' || 'pcs' || 'bks' => 'Pak',
          _ => 'Bal',
        };
        working = working.replaceRange(qtyMatch.start, qtyMatch.end, ' ');
      }

      var detectedPrice = 0;
      final priceMatches = priceRegex.allMatches(working).toList();
      if (priceMatches.isNotEmpty) {
        final lastMatch = priceMatches.last;
        final digits = (lastMatch.group(1) ?? '').replaceAll(RegExp(r'[.,]'), '');
        final val = int.tryParse(digits) ?? 0;
        if (val >= 500) {
          detectedPrice = val;
          working = working.replaceRange(lastMatch.start, lastMatch.end, ' ');
        }
      }

      final cleanName = working
          .replaceAll(RegExp(r'^[\d\.\-\)\s]+'), '')
          .replaceAll(RegExp(r'[@xX*]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      parsed.add(
        ParsedReceiptLine(
          rawText: trimmed,
          rawName: cleanName.isEmpty ? trimmed : cleanName,
          qty: qty > 0 ? qty : 1,
          unit: unit,
          unitPricePak: detectedPrice,
        ),
      );
    }

    return parsed;
  }

  static OcrMatchCandidate matchNormalized({
    required String normalizedInput,
    required List<ProductEntity> candidates,
    required Map<String, int> frozenWarehouseAliases,
    required OcrEvalConfig config,
  }) {
    if (normalizedInput.isEmpty || candidates.isEmpty) {
      return const OcrMatchCandidate(
        score: 0.0,
        matchedByAlias: false,
        band: OcrConfidenceBand.red,
      );
    }

    final productMap = {for (final p in candidates) if (p.id != null) p.id!: p};

    if (config == OcrEvalConfig.aliasThenLevenshtein) {
      final aliasProductId = frozenWarehouseAliases[normalizedInput];
      if (aliasProductId != null && productMap.containsKey(aliasProductId)) {
        final p = productMap[aliasProductId]!;
        return OcrMatchCandidate(
          productId: p.id,
          productName: p.name,
          score: 100.0,
          matchedByAlias: true,
          band: OcrConfidenceBand.green,
        );
      }
    }

    if (config == OcrEvalConfig.exactOnly) {
      for (final p in candidates) {
        if (normalize(p.name) == normalizedInput) {
          return OcrMatchCandidate(
            productId: p.id,
            productName: p.name,
            score: 100.0,
            matchedByAlias: false,
            band: OcrConfidenceBand.green,
          );
        }
      }
      return const OcrMatchCandidate(
        score: 0.0,
        matchedByAlias: false,
        band: OcrConfidenceBand.red,
      );
    }

    ProductEntity? bestProduct;
    var bestScore = -1.0;

    for (final p in candidates) {
      final normProduct = normalize(p.name);
      final score = similarityPercent(normalizedInput, normProduct);
      if (score > bestScore) {
        bestScore = score;
        bestProduct = p;
      }
    }

    final finalScore = bestScore < 0 ? 0.0 : bestScore;
    final band = bandForScore(finalScore);

    return OcrMatchCandidate(
      productId: finalScore >= 50.0 ? bestProduct?.id : null,
      productName: finalScore >= 50.0 ? bestProduct?.name : null,
      score: finalScore,
      matchedByAlias: false,
      band: band,
    );
  }

  static List<OcrVerificationLine> buildVerificationLines({
    required String rawOcrText,
    required List<ProductEntity> products,
    required Map<String, int> warehouseAliases,
    required int? defaultVehicleId,
  }) {
    final parsed = parseReceiptLines(rawOcrText);
    const uuid = Uuid();

    return parsed.map((line) {
      final normalizedName = normalize(line.rawName);
      final match = matchNormalized(
        normalizedInput: normalizedName,
        candidates: products,
        frozenWarehouseAliases: warehouseAliases,
        config: OcrEvalConfig.aliasThenLevenshtein,
      );

      final matchedProd = products.cast<ProductEntity?>().firstWhere(
            (p) => p?.id == match.productId,
            orElse: () => null,
          );
      final unitCost = line.unitPricePak > 0
          ? line.unitPricePak
          : (matchedProd?.defaultModalPak ?? 0);

      // Red lines (<50%) do not auto-bind product_id so Bos explicitly verifies or deletes.
      final autoSelectedProductId =
          match.band == OcrConfidenceBand.red ? null : match.productId;

      return OcrVerificationLine(
        lineId: uuid.v4(),
        rawText: line.rawText,
        rawNameText: line.rawName,
        normalizedName: normalizedName,
        matchedProductId: autoSelectedProductId,
        suggestedProductId: autoSelectedProductId,
        similarityScore: match.score,
        matchedByAlias: match.matchedByAlias,
        band: match.band,
        qty: line.qty,
        unit: line.unit,
        unitCostPak: unitCost,
        vehicleId: defaultVehicleId,
      );
    }).toList();
  }

  static List<OcrAbcComparisonRow> evaluateConfigs({
    required String rawOcrText,
    required List<ProductEntity> products,
    required Map<String, int> frozenAliases,
  }) {
    final parsed = parseReceiptLines(rawOcrText);
    return parsed.map((line) {
      final norm = normalize(line.rawName);
      return OcrAbcComparisonRow(
        rawLine: line.rawText,
        normalizedName: norm,
        configA: matchNormalized(
          normalizedInput: norm,
          candidates: products,
          frozenWarehouseAliases: const {},
          config: OcrEvalConfig.exactOnly,
        ),
        configB: matchNormalized(
          normalizedInput: norm,
          candidates: products,
          frozenWarehouseAliases: const {},
          config: OcrEvalConfig.levenshteinNoAlias,
        ),
        configC: matchNormalized(
          normalizedInput: norm,
          candidates: products,
          frozenWarehouseAliases: frozenAliases,
          config: OcrEvalConfig.aliasThenLevenshtein,
        ),
      );
    }).toList();
  }
}
