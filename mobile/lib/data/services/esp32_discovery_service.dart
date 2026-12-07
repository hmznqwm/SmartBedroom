import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'esp32_discovery_stub.dart'
    if (dart.library.io) 'esp32_discovery_io.dart' as platform_net;

/// Menemukan IP ESP32 SmartSleep secara otomatis di jaringan WiFi/hotspot aktif
/// tanpa memerlukan input IP manual dari pengguna.
class Esp32DiscoveryService {
  static const List<String> defaultFallbackHosts = [
    'SmartSleep-ESP32.local',
    '192.168.4.1',
  ];

  static String normalizeHost(String rawHost) {
    return rawHost
        .trim()
        .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
        .replaceAll('/', '')
        .trim();
  }

  /// Memvalidasi bahwa payload `/data` benar-benar berasal dari firmware
  /// SmartBedroom ESP32 (bukan router atau server HTTP lain).
  static bool isValidEsp32Telemetry(Map<String, dynamic> json) {
    if (json['valid'] != true) return false;
    const expectedKeys = [
      'dht_ok',
      'temp',
      'hum',
      'relay_raw',
      'gas_raw',
      'pir_raw',
      'wifi_ip',
    ];
    return expectedKeys.any(json.containsKey);
  }

  /// Menghasilkan daftar kandidat IP dalam subnet `/24` tanpa duplikat,
  /// memprioritaskan [preferredLastOctet] lalu rentang DHCP umum.
  static List<String> buildSubnetCandidates(
    String localIp, {
    int preferredLastOctet = 94,
  }) {
    final parts = localIp.split('.');
    if (parts.length != 4) return const [];
    final prefix = '${parts[0]}.${parts[1]}.${parts[2]}';
    final selfLastOctet = int.tryParse(parts[3]);

    final orderedOctets = <int>[];
    final seen = <int>{};

    void addOctet(int octet) {
      if (octet <= 0 || octet >= 255) return;
      if (octet == selfLastOctet) return;
      if (seen.add(octet)) {
        orderedOctets.add(octet);
      }
    }

    addOctet(preferredLastOctet);
    for (var i = 100; i <= 150; i++) {
      addOctet(i);
    }
    for (var i = 2; i <= 50; i++) {
      addOctet(i);
    }
    for (var i = 51; i <= 99; i++) {
      addOctet(i);
    }
    for (var i = 151; i <= 254; i++) {
      addOctet(i);
    }
    addOctet(1);

    return orderedOctets.map((octet) => '$prefix.$octet').toList(growable: false);
  }

  /// Memeriksa apakah [authority] (IP atau host:port) merespons endpoint `/data`
  /// dengan JSON telemetri SmartBedroom yang valid.
  static Future<bool> probeAuthority(
    String authority, {
    Duration timeout = const Duration(milliseconds: 550),
  }) async {
    final cleaned = normalizeHost(authority);
    if (cleaned.isEmpty) return false;
    try {
      final response = await http
          .get(
            Uri.parse('http://$cleaned/data'),
            headers: const {'Connection': 'close'},
          )
          .timeout(timeout);
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return false;
      return isValidEsp32Telemetry(decoded);
    } catch (_) {
      return false;
    }
  }

  static int _extractPreferredLastOctet(List<String> preferredHosts) {
    for (final raw in preferredHosts) {
      final host = normalizeHost(raw);
      final parts = host.split('.');
      if (parts.length == 4) {
        final octet = int.tryParse(parts[3]);
        if (octet != null && octet > 1 && octet < 255) {
          return octet;
        }
      }
    }
    return 94;
  }

  Future<String?> _findFirstResponsiveHost(
    List<String> candidates, {
    required Duration timeout,
    required int batchSize,
  }) async {
    for (var i = 0; i < candidates.length; i += batchSize) {
      final end = (i + batchSize < candidates.length)
          ? i + batchSize
          : candidates.length;
      final chunk = candidates.sublist(i, end);

      final completer = Completer<String?>();
      var remaining = chunk.length;

      for (final candidate in chunk) {
        probeAuthority(candidate, timeout: timeout).then((ok) {
          if (ok && !completer.isCompleted) {
            completer.complete(candidate);
            return;
          }
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        });
      }

      final match = await completer.future;
      if (match != null) return match;
    }
    return null;
  }

  /// Mencari IP/host ESP32 secara berurutan dari jalur tercepat:
  /// 1) Host tersimpan, mDNS (`SmartSleep-ESP32.local`), dan AP (`192.168.4.1`)
  /// 2) UDP broadcast port 4210
  /// 3) Pemindaian cepat subnet `/24` pada interface WiFi/hotspot aktif
  Future<String?> discoverHost({
    List<String> preferredHosts = const [],
  }) async {
    final quickHosts = <String>[];
    final seenQuick = <String>{};
    for (final raw in [...preferredHosts, ...defaultFallbackHosts]) {
      final normalized = normalizeHost(raw);
      if (normalized.isNotEmpty && seenQuick.add(normalized)) {
        quickHosts.add(normalized);
      }
    }

    if (quickHosts.isNotEmpty) {
      final quickHit = await _findFirstResponsiveHost(
        quickHosts,
        timeout: const Duration(milliseconds: 900),
        batchSize: quickHosts.length,
      );
      if (quickHit != null) return quickHit;
    }

    final udpIp = await platform_net.discoverViaUdpBroadcast(
      const Duration(milliseconds: 700),
    );
    if (udpIp != null &&
        await probeAuthority(
          udpIp,
          timeout: const Duration(milliseconds: 900),
        )) {
      return udpIp;
    }

    final localIps = await platform_net.getLocalPrivateIpv4s();
    final preferredOctet = _extractPreferredLastOctet(preferredHosts);
    for (final localIp in localIps) {
      final candidates = buildSubnetCandidates(
        localIp,
        preferredLastOctet: preferredOctet,
      );
      if (candidates.isEmpty) continue;
      final found = await _findFirstResponsiveHost(
        candidates,
        timeout: const Duration(milliseconds: 450),
        batchSize: 32,
      );
      if (found != null) return found;
    }

    return null;
  }
}
