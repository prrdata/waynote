class FactSource {
  const FactSource({
    required this.sourceType,
    required this.sourceName,
    required this.sourceUrl,
    required this.licenseId,
    required this.cacheAllowedOffline,
    required this.retrievedAt,
  });

  final String sourceType;
  final String sourceName;
  final String sourceUrl;
  final String licenseId;
  final bool cacheAllowedOffline;
  final DateTime retrievedAt;

  factory FactSource.fromJson(Map<String, dynamic> j) => FactSource(
        sourceType: j['source_type'] as String,
        sourceName: j['source_name'] as String,
        sourceUrl: j['source_url'] as String,
        licenseId: j['license_id'] as String,
        cacheAllowedOffline: j['cache_allowed_offline'] as bool? ?? true,
        retrievedAt: DateTime.parse(j['retrieved_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'source_type': sourceType,
        'source_name': sourceName,
        'source_url': sourceUrl,
        'license_id': licenseId,
        'cache_allowed_offline': cacheAllowedOffline,
        'retrieved_at': retrievedAt.toIso8601String(),
      };
}

class FactRecord {
  const FactRecord({
    required this.id,
    required this.factType,
    required this.claimText,
    required this.confidence,
    required this.verificationStatus,
    required this.checkCadenceDays,
    required this.lastVerifiedAt,
    required this.expiresAt,
    required this.sources,
  });

  final String id;
  final String factType;
  final String claimText;
  final double confidence;
  final String verificationStatus;
  final int checkCadenceDays;
  final DateTime lastVerifiedAt;
  final DateTime expiresAt;
  final List<FactSource> sources;

  int get distinctSourceCount => sources.map((s) => s.sourceType).toSet().length;

  bool isExpired(DateTime now) => now.isAfter(expiresAt);

  factory FactRecord.fromJson(Map<String, dynamic> j) => FactRecord(
        id: j['id'] as String,
        factType: j['fact_type'] as String,
        claimText: j['claim_text'] as String,
        confidence: (j['confidence'] as num).toDouble(),
        verificationStatus: j['verification_status'] as String,
        checkCadenceDays: (j['check_cadence_days'] as num).toInt(),
        lastVerifiedAt: DateTime.parse(j['last_verified_at'] as String),
        expiresAt: DateTime.parse(j['expires_at'] as String),
        sources: (j['sources'] as List<dynamic>)
            .map((s) => FactSource.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fact_type': factType,
        'claim_text': claimText,
        'confidence': confidence,
        'verification_status': verificationStatus,
        'check_cadence_days': checkCadenceDays,
        'last_verified_at': lastVerifiedAt.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'sources': sources.map((s) => s.toJson()).toList(),
      };
}
