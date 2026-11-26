enum OcrConfidenceBand { green, yellow, red }

enum OcrEvalConfig {
  exactOnly, // Config A
  levenshteinNoAlias, // Config B
  aliasThenLevenshtein, // Config C
}

class OcrValidationException implements Exception {
  const OcrValidationException(this.message);
  final String message;
}

class ProductAliasEntity {
  const ProductAliasEntity({
    required this.id,
    required this.warehouseId,
    required this.warehouseName,
    required this.rawAlias,
    required this.normalizedAlias,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.createdAt,
  });

  final int id;
  final int warehouseId;
  final String warehouseName;
  final String rawAlias;
  final String normalizedAlias;
  final int productId;
  final String productCode;
  final String productName;
  final String createdAt;

  factory ProductAliasEntity.fromMap(Map<String, Object?> map) {
    return ProductAliasEntity(
      id: map['id'] as int,
      warehouseId: map['warehouse_id'] as int,
      warehouseName: (map['warehouse_name'] as String?) ?? '-',
      rawAlias: map['raw_alias'] as String,
      normalizedAlias: map['normalized_alias'] as String,
      productId: map['product_id'] as int,
      productCode: (map['product_code'] as String?) ?? '-',
      productName: (map['product_name'] as String?) ?? '-',
      createdAt: map['created_at'] as String,
    );
  }
}

class OcrVerificationLine {
  const OcrVerificationLine({
    required this.lineId,
    required this.rawText,
    required this.rawNameText,
    required this.normalizedName,
    this.matchedProductId,
    this.suggestedProductId,
    required this.similarityScore,
    required this.matchedByAlias,
    required this.band,
    required this.qty,
    required this.unit, // 'Bal' | 'Dus' | 'Pak'
    required this.unitCostPak,
    this.vehicleId,
  });

  final String lineId;
  final String rawText;
  final String rawNameText;
  final String normalizedName;
  final int? matchedProductId;
  final int? suggestedProductId;
  final double similarityScore;
  final bool matchedByAlias;
  final OcrConfidenceBand band;
  final int qty;
  final String unit;
  final int unitCostPak;
  final int? vehicleId;

  bool get wasCorrected =>
      matchedProductId != null && matchedProductId != suggestedProductId;

  OcrVerificationLine copyWith({
    int? matchedProductId,
    bool clearProduct = false,
    double? similarityScore,
    bool? matchedByAlias,
    OcrConfidenceBand? band,
    int? qty,
    String? unit,
    int? unitCostPak,
    int? vehicleId,
  }) {
    return OcrVerificationLine(
      lineId: lineId,
      rawText: rawText,
      rawNameText: rawNameText,
      normalizedName: normalizedName,
      matchedProductId:
          clearProduct ? null : (matchedProductId ?? this.matchedProductId),
      suggestedProductId: suggestedProductId,
      similarityScore: similarityScore ?? this.similarityScore,
      matchedByAlias: matchedByAlias ?? this.matchedByAlias,
      band: band ?? this.band,
      qty: qty ?? this.qty,
      unit: unit ?? this.unit,
      unitCostPak: unitCostPak ?? this.unitCostPak,
      vehicleId: vehicleId ?? this.vehicleId,
    );
  }

  Map<String, dynamic> toJson() => {
        'line_id': lineId,
        'raw_text': rawText,
        'raw_name_text': rawNameText,
        'normalized_name': normalizedName,
        'matched_product_id': matchedProductId,
        'suggested_product_id': suggestedProductId,
        'similarity_score': similarityScore,
        'matched_by_alias': matchedByAlias,
        'band': band.name,
        'qty': qty,
        'unit': unit,
        'unit_cost_pak': unitCostPak,
        'vehicle_id': vehicleId,
      };

  factory OcrVerificationLine.fromJson(Map<String, dynamic> json) {
    final bandName = (json['band'] as String?) ?? 'red';
    return OcrVerificationLine(
      lineId: json['line_id'] as String,
      rawText: json['raw_text'] as String,
      rawNameText: json['raw_name_text'] as String,
      normalizedName: json['normalized_name'] as String,
      matchedProductId: json['matched_product_id'] as int?,
      suggestedProductId: json['suggested_product_id'] as int?,
      similarityScore: (json['similarity_score'] as num).toDouble(),
      matchedByAlias: (json['matched_by_alias'] as bool?) ?? false,
      band: OcrConfidenceBand.values.firstWhere(
        (b) => b.name == bandName,
        orElse: () => OcrConfidenceBand.red,
      ),
      qty: (json['qty'] as int?) ?? 1,
      unit: (json['unit'] as String?) ?? 'Bal',
      unitCostPak: (json['unit_cost_pak'] as int?) ?? 0,
      vehicleId: json['vehicle_id'] as int?,
    );
  }
}

class OcrDraftEntity {
  const OcrDraftEntity({
    required this.id,
    required this.clientUuid,
    required this.tripId,
    required this.warehouseId,
    required this.warehouseName,
    this.invoiceNo,
    this.photoPath,
    required this.rawOcrText,
    required this.itemsJson,
    required this.status,
    required this.updatedAt,
  });

  final int id;
  final String clientUuid;
  final int tripId;
  final int warehouseId;
  final String warehouseName;
  final String? invoiceNo;
  final String? photoPath;
  final String rawOcrText;
  final String itemsJson;
  final String status;
  final String updatedAt;
}

class OcrMatchCandidate {
  const OcrMatchCandidate({
    this.productId,
    this.productName,
    required this.score,
    required this.matchedByAlias,
    required this.band,
  });

  final int? productId;
  final String? productName;
  final double score;
  final bool matchedByAlias;
  final OcrConfidenceBand band;
}

class OcrAbcComparisonRow {
  const OcrAbcComparisonRow({
    required this.rawLine,
    required this.normalizedName,
    required this.configA,
    required this.configB,
    required this.configC,
  });

  final String rawLine;
  final String normalizedName;
  final OcrMatchCandidate configA;
  final OcrMatchCandidate configB;
  final OcrMatchCandidate configC;
}
