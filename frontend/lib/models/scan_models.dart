class WarningSign {
  const WarningSign({
    required this.evidence,
    required this.reason,
    required this.explanation,
    required this.severity,
  });

  final String evidence;
  final String reason;
  final String explanation;
  final String severity;

  factory WarningSign.fromJson(Map<String, dynamic> json) {
    return WarningSign(
      evidence: json['evidence']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      explanation: json['explanation']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'medium',
    );
  }
}

class ScanResult {
  const ScanResult({
    this.scanId,
    required this.scanType,
    required this.riskLevel,
    required this.category,
    required this.summary,
    required this.analysisSource,
    required this.warningSigns,
    required this.recommendedActions,
    required this.verificationChecklist,
    required this.uncertainties,
    required this.language,
    required this.explanation,
    this.hindiExplanation,
    required this.redactedInputPreview,
    required this.extractedDetails,
    this.createdAt,
    required this.advisoryDisclaimer,
  });

  final String? scanId;
  final String scanType;
  final String riskLevel;
  final String category;
  final String summary;
  final String analysisSource;
  final List<WarningSign> warningSigns;
  final List<String> recommendedActions;
  final List<String> verificationChecklist;
  final List<String> uncertainties;
  final String language;
  final String explanation;
  final String? hindiExplanation;
  final String redactedInputPreview;
  final Map<String, dynamic> extractedDetails;
  final DateTime? createdAt;
  final String advisoryDisclaimer;

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    return ScanResult(
      scanId: json['scan_id']?.toString(),
      scanType: json['scan_type']?.toString() ?? 'message',
      riskLevel: json['risk_level']?.toString() ?? 'INCONCLUSIVE',
      category: json['category']?.toString() ?? 'Assessment',
      summary: json['summary']?.toString() ?? '',
      analysisSource: json['analysis_source']?.toString() ?? 'FraudShield AI',
      warningSigns: (json['warning_signs'] as List<dynamic>? ?? [])
          .map((e) => WarningSign.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      recommendedActions: (json['recommended_actions'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      verificationChecklist: (json['verification_checklist'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      uncertainties: (json['uncertainties'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      language: json['language']?.toString() ?? 'en',
      explanation: json['explanation']?.toString() ?? '',
      hindiExplanation: json['hindi_explanation']?.toString(),
      redactedInputPreview: json['redacted_input_preview']?.toString() ?? '',
      extractedDetails: Map<String, dynamic>.from(json['extracted_details'] as Map? ?? {}),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      advisoryDisclaimer: json['advisory_disclaimer']?.toString() ??
          'Advisory only: FraudShield AI never transfers money, blocks bank accounts, or accesses banking systems.',
    );
  }
}

class CompareScansResult {
  const CompareScansResult({
    required this.original,
    required this.modified,
    required this.addedWarningSigns,
    required this.removedWarningSigns,
    required this.persistingWarningSigns,
    required this.riskShift,
  });

  final ScanResult original;
  final ScanResult modified;
  final List<WarningSign> addedWarningSigns;
  final List<WarningSign> removedWarningSigns;
  final List<WarningSign> persistingWarningSigns;
  final String riskShift;

  factory CompareScansResult.fromJson(Map<String, dynamic> json) {
    return CompareScansResult(
      original: ScanResult.fromJson(Map<String, dynamic>.from(json['original'] as Map)),
      modified: ScanResult.fromJson(Map<String, dynamic>.from(json['modified'] as Map)),
      addedWarningSigns: (json['added_warning_signs'] as List<dynamic>? ?? [])
          .map((e) => WarningSign.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      removedWarningSigns: (json['removed_warning_signs'] as List<dynamic>? ?? [])
          .map((e) => WarningSign.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      persistingWarningSigns: (json['persisting_warning_signs'] as List<dynamic>? ?? [])
          .map((e) => WarningSign.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      riskShift: json['risk_shift']?.toString() ?? '',
    );
  }
}

class TransactionSample {
  const TransactionSample({
    required this.sampleId,
    required this.groundTruthLabel,
    required this.hourOfDay,
    required this.features,
  });

  final String sampleId;
  final String groundTruthLabel;
  final int hourOfDay;
  final Map<String, double> features;

  factory TransactionSample.fromJson(Map<String, dynamic> json) {
    final rawFeat = Map<String, dynamic>.from(json['features'] as Map);
    final parsed = <String, double>{};
    rawFeat.forEach((k, v) {
      parsed[k] = (v as num).toDouble();
    });
    return TransactionSample(
      sampleId: json['sample_id']?.toString() ?? '',
      groundTruthLabel: json['ground_truth_label']?.toString() ?? 'legit',
      hourOfDay: (json['hour_of_day'] as num?)?.toInt() ?? 0,
      features: parsed,
    );
  }
}

class FeatureContribution {
  const FeatureContribution({
    required this.feature,
    required this.label,
    required this.contribution,
    required this.direction,
    required this.absImpact,
  });

  final String feature;
  final String label;
  final double contribution;
  final String direction;
  final double absImpact;

  factory FeatureContribution.fromJson(Map<String, dynamic> json) {
    return FeatureContribution(
      feature: json['feature']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      contribution: (json['contribution'] as num).toDouble(),
      direction: json['direction']?.toString() ?? 'decreases_risk',
      absImpact: (json['abs_impact'] as num).toDouble(),
    );
  }
}

class MLPredictResult {
  const MLPredictResult({
    this.scanId,
    required this.fraudProbability,
    required this.legitProbability,
    required this.threshold,
    required this.isFraud,
    required this.riskLevel,
    required this.analysisSource,
    required this.topContributions,
    required this.modelLimitations,
    this.geminiExplanation,
    this.geminiExplanationSource,
    required this.advisoryDisclaimer,
  });

  final String? scanId;
  final double fraudProbability;
  final double legitProbability;
  final double threshold;
  final bool isFraud;
  final String riskLevel;
  final String analysisSource;
  final List<FeatureContribution> topContributions;
  final List<String> modelLimitations;
  final String? geminiExplanation;
  final String? geminiExplanationSource;
  final String advisoryDisclaimer;

  factory MLPredictResult.fromJson(Map<String, dynamic> json) {
    return MLPredictResult(
      scanId: json['scan_id']?.toString(),
      fraudProbability: (json['fraud_probability'] as num).toDouble(),
      legitProbability: (json['legit_probability'] as num).toDouble(),
      threshold: (json['threshold'] as num).toDouble(),
      isFraud: json['is_fraud'] as bool? ?? false,
      riskLevel: json['risk_level']?.toString() ?? 'low',
      analysisSource: json['analysis_source']?.toString() ?? 'Live ML Prediction',
      topContributions: (json['top_contributions'] as List<dynamic>? ?? [])
          .map((e) => FeatureContribution.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      modelLimitations: (json['model_limitations'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      geminiExplanation: json['gemini_explanation']?.toString(),
      geminiExplanationSource: json['gemini_explanation_source']?.toString(),
      advisoryDisclaimer: json['advisory_disclaimer']?.toString() ?? '',
    );
  }
}

class ThresholdRow {
  const ThresholdRow({
    required this.threshold,
    required this.tp,
    required this.fp,
    required this.tn,
    required this.fn,
    required this.precision,
    required this.recall,
    required this.f1,
    required this.falsePositiveRate,
  });

  final double threshold;
  final int tp;
  final int fp;
  final int tn;
  final int fn;
  final double precision;
  final double recall;
  final double f1;
  final double falsePositiveRate;

  factory ThresholdRow.fromJson(Map<String, dynamic> json) {
    return ThresholdRow(
      threshold: (json['threshold'] as num).toDouble(),
      tp: (json['tp'] as num).toInt(),
      fp: (json['fp'] as num).toInt(),
      tn: (json['tn'] as num).toInt(),
      fn: (json['fn'] as num).toInt(),
      precision: (json['precision'] as num).toDouble(),
      recall: (json['recall'] as num).toDouble(),
      f1: (json['f1'] as num).toDouble(),
      falsePositiveRate: (json['false_positive_rate'] as num).toDouble(),
    );
  }
}

class ModelInfoData {
  const ModelInfoData({
    required this.modelName,
    required this.datasetName,
    required this.datasetTransactions,
    required this.datasetFrauds,
    required this.datasetPrevalencePct,
    required this.rocAuc,
    required this.prAuc,
    required this.limitations,
    required this.thresholdRows,
    required this.prCurve,
    required this.notes,
  });

  final String modelName;
  final String datasetName;
  final int datasetTransactions;
  final int datasetFrauds;
  final double datasetPrevalencePct;
  final double rocAuc;
  final double prAuc;
  final List<String> limitations;
  final List<ThresholdRow> thresholdRows;
  final List<Map<String, double>> prCurve;
  final List<String> notes;

  factory ModelInfoData.fromJson(Map<String, dynamic> json) {
    final eval = Map<String, dynamic>.from(json['threshold_evaluation'] as Map);
    return ModelInfoData(
      modelName: json['model_name']?.toString() ?? '',
      datasetName: json['dataset_name']?.toString() ?? '',
      datasetTransactions: (json['dataset_transactions'] as num).toInt(),
      datasetFrauds: (json['dataset_frauds'] as num).toInt(),
      datasetPrevalencePct: (json['dataset_prevalence_pct'] as num).toDouble(),
      rocAuc: (eval['roc_auc'] as num).toDouble(),
      prAuc: (eval['pr_auc'] as num).toDouble(),
      limitations: (json['limitations'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      thresholdRows: (eval['threshold_comparison'] as List<dynamic>? ?? [])
          .map((e) => ThresholdRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      prCurve: (eval['pr_curve'] as List<dynamic>? ?? [])
          .map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return {
              'recall': (m['recall'] as num).toDouble(),
              'precision': (m['precision'] as num).toDouble(),
            };
          })
          .toList(),
      notes: (eval['notes'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class HistoryRecord {
  const HistoryRecord({
    required this.scanId,
    required this.scanType,
    required this.riskLevel,
    required this.category,
    required this.summary,
    required this.analysisSource,
    required this.redactedInputPreview,
    required this.result,
    required this.createdAt,
  });

  final String scanId;
  final String scanType;
  final String riskLevel;
  final String category;
  final String summary;
  final String analysisSource;
  final String redactedInputPreview;
  final ScanResult result;
  final DateTime createdAt;

  factory HistoryRecord.fromJson(Map<String, dynamic> json) {
    return HistoryRecord(
      scanId: json['scan_id']?.toString() ?? '',
      scanType: json['scan_type']?.toString() ?? 'message',
      riskLevel: json['risk_level']?.toString() ?? 'INCONCLUSIVE',
      category: json['category']?.toString() ?? '',
      summary: json['summary']?.toString() ?? '',
      analysisSource: json['analysis_source']?.toString() ?? '',
      redactedInputPreview: json['redacted_input_preview']?.toString() ?? '',
      result: ScanResult.fromJson(Map<String, dynamic>.from(json['result'] as Map? ?? json)),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class AnalyticsData {
  const AnalyticsData({
    required this.totalScans,
    required this.highRiskCount,
    required this.suspiciousCount,
    required this.lowRiskCount,
    required this.inconclusiveCount,
    required this.weeklyActivity,
    required this.riskDistribution,
    required this.categoryBreakdown,
    required this.topWarningSigns,
    required this.recommendations,
  });

  final int totalScans;
  final int highRiskCount;
  final int suspiciousCount;
  final int lowRiskCount;
  final int inconclusiveCount;
  final List<Map<String, dynamic>> weeklyActivity;
  final Map<String, int> riskDistribution;
  final Map<String, int> categoryBreakdown;
  final List<Map<String, dynamic>> topWarningSigns;
  final List<String> recommendations;

  factory AnalyticsData.fromJson(Map<String, dynamic> json) {
    final rd = <String, int>{};
    (json['risk_distribution'] as Map? ?? {}).forEach((k, v) {
      rd[k.toString()] = (v as num).toInt();
    });
    final cb = <String, int>{};
    (json['category_breakdown'] as Map? ?? {}).forEach((k, v) {
      cb[k.toString()] = (v as num).toInt();
    });
    return AnalyticsData(
      totalScans: (json['total_scans'] as num?)?.toInt() ?? 0,
      highRiskCount: (json['high_risk_count'] as num?)?.toInt() ?? 0,
      suspiciousCount: (json['suspicious_count'] as num?)?.toInt() ?? 0,
      lowRiskCount: (json['low_risk_count'] as num?)?.toInt() ?? 0,
      inconclusiveCount: (json['inconclusive_count'] as num?)?.toInt() ?? 0,
      weeklyActivity: (json['weekly_activity'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      riskDistribution: rd,
      categoryBreakdown: cb,
      topWarningSigns: (json['top_warning_signs'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      recommendations: (json['recommendations'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    this.email,
    required this.displayName,
    required this.isGuest,
    required this.preferredLanguage,
    required this.themeMode,
    required this.dataRetentionDays,
    required this.saveScanHistory,
    required this.saveConversations,
    required this.biometricLockEnabled,
    required this.notificationsEnabled,
  });

  final String uid;
  final String? email;
  final String displayName;
  final bool isGuest;
  final String preferredLanguage;
  final String themeMode;
  final int dataRetentionDays;
  final bool saveScanHistory;
  final bool saveConversations;
  final bool biometricLockEnabled;
  final bool notificationsEnabled;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      uid: json['uid']?.toString() ?? 'guest-local',
      email: json['email']?.toString(),
      displayName: json['display_name']?.toString() ?? 'FraudShield User',
      isGuest: json['is_guest'] as bool? ?? true,
      preferredLanguage: json['preferred_language']?.toString() ?? 'en',
      themeMode: json['theme_mode']?.toString() ?? 'light',
      dataRetentionDays: (json['data_retention_days'] as num?)?.toInt() ?? 30,
      saveScanHistory: json['save_scan_history'] as bool? ?? true,
      saveConversations: json['save_conversations'] as bool? ?? true,
      biometricLockEnabled: json['biometric_lock_enabled'] as bool? ?? false,
      notificationsEnabled: json['notifications_enabled'] as bool? ?? true,
    );
  }
}
