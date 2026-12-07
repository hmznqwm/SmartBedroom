import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/sleep_history_record.dart';
import '../models/sleep_telemetry.dart';

/// Client HTTP untuk terhubung ke Backend Rust SmartBedroom (mode online)
/// ketika HP berada di luar jaringan WiFi/hotspot kamar ESP32.
class CloudApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'CLOUD_API_URL',
    defaultValue: 'https://smartbedroom-backend-production.up.railway.app',
  );
  static const String defaultApiKey = String.fromEnvironment(
    'CLOUD_API_KEY',
    defaultValue: '',
  );

  final String baseUrl;
  final String apiKey;

  CloudApiService({
    String? baseUrl,
    String? apiKey,
  })  : baseUrl = normalizeBaseUrl(baseUrl ?? defaultBaseUrl),
        apiKey = (apiKey ?? defaultApiKey).trim();

  bool get isConfigured => baseUrl.isNotEmpty;

  static String normalizeBaseUrl(String raw) {
    var cleaned = raw.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }

  Map<String, String> _headers({bool jsonBody = false}) {
    return {
      'Connection': 'close',
      if (jsonBody) 'Content-Type': 'application/json',
      if (apiKey.isNotEmpty) 'X-Api-Key': apiKey,
    };
  }

  Future<SleepTelemetryData> fetchLatestTelemetry({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (!isConfigured) {
      throw StateError('Cloud backend URL belum dikonfigurasi');
    }
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/telemetry/latest'),
          headers: _headers(),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid cloud telemetry JSON');
    }
    return SleepTelemetryData.fromJson(decoded);
  }

  Future<List<SleepHistoryRecord>> fetchHistory({
    int limit = 100,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (!isConfigured) return const [];
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/history?limit=$limit'),
          headers: _headers(),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    final rawList = decoded is Map<String, dynamic>
        ? (decoded['records'] as List<dynamic>? ?? const [])
        : (decoded is List<dynamic> ? decoded : const []);

    return rawList
        .whereType<Map<String, dynamic>>()
        .map(SleepHistoryRecord.fromJson)
        .toList();
  }

  Future<void> sendCommand(
    String action, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (!isConfigured) {
      throw StateError('Cloud backend URL belum dikonfigurasi');
    }
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/commands'),
          headers: _headers(jsonBody: true),
          body: jsonEncode({'action': action}),
        )
        .timeout(timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}');
    }
  }

  Future<void> clearHistory({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (!isConfigured) return;
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/history'),
          headers: _headers(),
        )
        .timeout(timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}');
    }
  }
}
