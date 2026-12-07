import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/sleep_telemetry.dart';

class Esp32ApiService {
  static const Map<String, String> _headers = {'Connection': 'close'};

  Future<SleepTelemetryData> fetchTelemetry(String host) async {
    final uri = Uri.parse('http://$host/data');
    final response = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(milliseconds: 1800));

    if (response.statusCode == 200) {
      final Map<String, dynamic> jsonMap = jsonDecode(response.body);
      return SleepTelemetryData.fromJson(jsonMap);
    } else {
      throw Exception('Server responded with status: ${response.statusCode}');
    }
  }

  Future<void> sendCommand(String host, String action) async {
    final uri = Uri.parse('http://$host$action');
    final response = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(milliseconds: 1800));
    if (response.statusCode != 200) {
      throw Exception('Server responded with status: ${response.statusCode}');
    }
  }
}
