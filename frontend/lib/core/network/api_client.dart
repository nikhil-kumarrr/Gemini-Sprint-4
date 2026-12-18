import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../models/scan_models.dart';
import '../config/app_config.dart';

class ApiClient {
  ApiClient({String? baseUrl, String? guestId})
      : _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _guestId = guestId ?? 'guest-local' {
    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json'},
      ),
    );
  }

  late Dio _dio;
  String _baseUrl;
  String _guestId;
  String? _bearerToken;

  String get baseUrl => _baseUrl;
  String get guestId => _guestId;

  void updateConfig({String? baseUrl, String? guestId, String? bearerToken}) {
    if (baseUrl != null && baseUrl.isNotEmpty) {
      _baseUrl = baseUrl.replaceAll(RegExp(r'/$'), '');
      _dio.options.baseUrl = _baseUrl;
    }
    if (guestId != null && guestId.isNotEmpty) {
      _guestId = guestId;
    }
    _bearerToken = bearerToken;
  }

  Options _authOptions() {
    final headers = <String, dynamic>{'X-Guest-Id': _guestId};
    if (_bearerToken != null && _bearerToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_bearerToken';
    }
    return Options(headers: headers);
  }

  Future<Map<String, dynamic>> health() async {
    final res = await _dio.get('/health');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> ready() async {
    final res = await _dio.get('/ready');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<ScanResult> scanMessage({
    required String content,
    String channel = 'sms',
    String language = 'en',
    bool demoMode = false,
  }) async {
    final res = await _dio.post(
      '/api/v1/scans/message',
      options: _authOptions(),
      data: {
        'content': content,
        'channel': channel,
        'language': language,
        'save_to_history': true,
        'demo_mode': demoMode,
      },
    );
    return ScanResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<ScanResult> scanScreenshot({
    required Uint8List bytes,
    required String filename,
    required bool consentConfirmed,
    String extractedHint = '',
    String language = 'en',
    bool demoMode = false,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'consent_confirmed': consentConfirmed.toString(),
      'extracted_hint': extractedHint,
      'language': language,
      'save_to_history': 'true',
      'demo_mode': demoMode.toString(),
    });
    final res = await _dio.post(
      '/api/v1/scans/screenshot',
      options: _authOptions(),
      data: formData,
    );
    return ScanResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<ScanResult> scanQr({
    required String payload,
    String language = 'en',
    bool demoMode = false,
  }) async {
    final res = await _dio.post(
      '/api/v1/scans/qr',
      options: _authOptions(),
      data: {
        'payload': payload,
        'language': language,
        'save_to_history': true,
        'demo_mode': demoMode,
      },
    );
    return ScanResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<ScanResult> scanUpi({
    required String upiId,
    required String payeeName,
    double? amount,
    String note = '',
    String requestType = 'unknown',
    String rawText = '',
    String language = 'en',
    bool demoMode = false,
  }) async {
    final res = await _dio.post(
      '/api/v1/scans/upi',
      options: _authOptions(),
      data: {
        'upi_id': upiId,
        'payee_name': payeeName,
        'amount': amount,
        'note': note,
        'request_type': requestType,
        'raw_text': rawText,
        'language': language,
        'save_to_history': true,
        'demo_mode': demoMode,
      },
    );
    return ScanResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<ScanResult> scanUrl({
    required String url,
    String context = '',
    String language = 'en',
    bool demoMode = false,
  }) async {
    final res = await _dio.post(
      '/api/v1/scans/url',
      options: _authOptions(),
      data: {
        'url': url,
        'context': context,
        'language': language,
        'save_to_history': true,
        'demo_mode': demoMode,
      },
    );
    return ScanResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<CompareScansResult> compareScans({
    required String originalContent,
    required String modifiedContent,
    String language = 'en',
  }) async {
    final res = await _dio.post(
      '/api/v1/scans/compare',
      options: _authOptions(),
      data: {
        'original_content': originalContent,
        'modified_content': modifiedContent,
        'language': language,
      },
    );
    return CompareScansResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Map<String, dynamic>> assistantChat({
    required String message,
    String? conversationId,
    String? scanId,
    Map<String, dynamic>? scanContext,
    String language = 'en',
    bool demoMode = false,
  }) async {
    final res = await _dio.post(
      '/api/v1/assistant/chat',
      options: _authOptions(),
      data: {
        'message': message,
        'conversation_id': conversationId,
        'scan_id': scanId,
        'scan_context': scanContext,
        'language': language,
        'save_history': true,
        'demo_mode': demoMode,
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<ModelInfoData> getModelInfo() async {
    final res = await _dio.get('/api/v1/model/info');
    return ModelInfoData.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<TransactionSample>> getTransactionSamples({
    String kind = 'all',
    int limit = 6,
    int? seed,
  }) async {
    final res = await _dio.get(
      '/api/v1/transactions/samples',
      queryParameters: {
        'kind': kind,
        'limit': limit,
        'seed': ?seed,
      },
    );
    return (res.data as List<dynamic>)
        .map((e) => TransactionSample.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<MLPredictResult> predictTransaction({
    required Map<String, double> transaction,
    double threshold = 0.5,
    bool includeGeminiExplanation = true,
    String language = 'en',
  }) async {
    final res = await _dio.post(
      '/api/v1/transactions/predict',
      options: _authOptions(),
      data: {
        'transaction': transaction,
        'threshold': threshold,
        'include_gemini_explanation': includeGeminiExplanation,
        'language': language,
        'save_to_history': true,
      },
    );
    return MLPredictResult.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<List<HistoryRecord>> getHistory({
    String search = '',
    String riskLevel = '',
    String scanType = '',
  }) async {
    final res = await _dio.get(
      '/api/v1/history',
      options: _authOptions(),
      queryParameters: {
        if (search.isNotEmpty) 'search': search,
        if (riskLevel.isNotEmpty) 'risk_level': riskLevel,
        if (scanType.isNotEmpty) 'scan_type': scanType,
        'limit': 50,
      },
    );
    final items = res.data['items'] as List<dynamic>? ?? [];
    return items
        .map((e) => HistoryRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> deleteHistoryItem(String scanId) async {
    await _dio.delete('/api/v1/history/$scanId', options: _authOptions());
  }

  Future<void> clearHistory() async {
    await _dio.delete('/api/v1/history', options: _authOptions());
  }

  Future<AnalyticsData> getAnalytics() async {
    final res = await _dio.get('/api/v1/analytics', options: _authOptions());
    return AnalyticsData.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<Uint8List> downloadReportPdf(String scanId) async {
    final res = await _dio.get<List<int>>(
      '/api/v1/reports/$scanId',
      options: Options(
        headers: _authOptions().headers,
        responseType: ResponseType.bytes,
      ),
    );
    return Uint8List.fromList(res.data ?? []);
  }

  Future<UserProfile> getProfile() async {
    final res = await _dio.get('/api/v1/profile', options: _authOptions());
    return UserProfile.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> updates) async {
    final res = await _dio.patch(
      '/api/v1/profile',
      options: _authOptions(),
      data: updates,
    );
    return UserProfile.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<void> deleteAccount() async {
    await _dio.delete('/api/v1/account', options: _authOptions());
  }
}
