import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/data/services/esp32_discovery_service.dart';

void main() {
  test('isValidEsp32Telemetry accepts SmartBedroom JSON and rejects unrelated JSON', () {
    expect(
      Esp32DiscoveryService.isValidEsp32Telemetry({
        'valid': true,
        'relay': false,
        'dht_ok': true,
        'temp': 28.5,
      }),
      isTrue,
    );

    expect(
      Esp32DiscoveryService.isValidEsp32Telemetry({
        'status': 'ok',
        'router': 'tp-link',
      }),
      isFalse,
    );

    expect(
      Esp32DiscoveryService.isValidEsp32Telemetry({'valid': false}),
      isFalse,
    );
  });

  test('buildSubnetCandidates orders gateway and nearby IPs without duplicates', () {
    final candidates = Esp32DiscoveryService.buildSubnetCandidates(
      '192.168.1.45',
    );
    expect(candidates.contains('192.168.1.45'), isFalse);
    expect(candidates.contains('192.168.1.0'), isFalse);
    expect(candidates.contains('192.168.1.255'), isFalse);
    expect(candidates.length, 253);
    expect(candidates.toSet().length, 253);
    expect(candidates.first, '192.168.1.94');
  });

  test('probeHost detects running SmartBedroom HTTP server and rejects other servers', () async {
    final espServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    espServer.listen((req) async {
      if (req.uri.path == '/data') {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'valid': true,
          'relay': false,
          'relay_raw': 'HIGH',
          'dht_ok': true,
          'temp': 27.5,
          'hum': 70.0,
        }));
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });

    final otherServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    otherServer.listen((req) async {
      req.response.statusCode = 200;
      req.response.write('<html>Not ESP32</html>');
      await req.response.close();
    });

    addTearDown(() async {
      await espServer.close(force: true);
      await otherServer.close(force: true);
    });

    expect(
      await Esp32DiscoveryService.probeAuthority(
        '127.0.0.1:${espServer.port}',
      ),
      isTrue,
    );
    expect(
      await Esp32DiscoveryService.probeAuthority(
        '127.0.0.1:${otherServer.port}',
      ),
      isFalse,
    );
  });
}
