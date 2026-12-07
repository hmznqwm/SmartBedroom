import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/data/services/cloud_api_service.dart';

void main() {
  test('CloudApiService fetches latest telemetry, history, and queues commands', () async {
    String? postedAction;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.method == 'GET' && req.uri.path == '/api/telemetry/latest') {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'valid': true,
          'online': true,
          'relay': true,
          'auto': true,
          'lamp': false,
          'dht_ok': true,
          'temp': 25.2,
          'hum': 48.0,
          'motion_per_min': 0,
          'pir_count': 2,
          'sound_dba': 28.0,
          'sound_raw': 1300,
          'gas_ppm': 42.0,
          'gas_raw': 390,
          'preheating': false,
        }));
      } else if (req.method == 'GET' && req.uri.path == '/api/history') {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'ok': true,
          'records': [
            {
              'id': 7,
              'timestamp': '2026-12-02T22:15:00+07:00',
              'dateStr': '2026-12-02',
              'timeStr': '22:15:00',
              'status': 'Indeks tinggi',
              'isComfortable': true,
              'pirCount': 2,
              'snoreCount': 0,
              'soundLevel': 1300,
              'temp': 25.2,
              'hum': 48.0,
              'gasRaw': 390,
              'fanActive': true,
              'lampActive': false,
              'measurements': {
                'motion_per_min': 0,
                'sound_dba': 28.0,
                'temp': 25.2,
                'hum': 48.0,
                'gas_ppm': 42.0,
                'preheating': false,
                'score': 100.0,
                'category': 'Indeks tinggi',
              },
            },
          ],
        }));
      } else if (req.method == 'POST' && req.uri.path == '/api/commands') {
        final body = await utf8.decoder.bind(req).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        postedAction = decoded['action'] as String?;
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({'ok': true, 'queued_id': 1}));
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });

    addTearDown(() => server.close(force: true));

    final baseUrl = 'http://127.0.0.1:${server.port}';
    final service = CloudApiService(baseUrl: baseUrl);

    final telemetry = await service.fetchLatestTelemetry();
    expect(telemetry.valid, isTrue);
    expect(telemetry.temp, 25.2);
    expect(telemetry.relayState, isTrue);

    final history = await service.fetchHistory();
    expect(history.length, 1);
    expect(history.first.status, 'Indeks tinggi');
    expect(history.first.measurements?.score, 100.0);

    await service.sendCommand('/lamp_on');
    expect(postedAction, '/lamp_on');
  });
}
