import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _cellularOrVirtualPrefixes = [
  'rmnet',
  'ccmni',
  'pdp_ip',
  'tun',
  'tap',
  'ppp',
  'vpn',
  'veth',
  'docker',
  'br-',
];

const _preferredWifiPrefixes = [
  'wlan',
  'wifi',
  'wi-fi',
  'en',
  'ap',
  'swlan',
  'eth',
];

bool _isPrivateIpv4(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return false;
  final octets = parts.map(int.tryParse).toList();
  if (octets.any((o) => o == null || o < 0 || o > 255)) return false;
  final a = octets[0]!;
  final b = octets[1]!;
  if (a == 10) return true;
  if (a == 172 && b >= 16 && b <= 31) return true;
  if (a == 192 && b == 168) return true;
  return false;
}

int _interfacePriority(String name) {
  final lower = name.toLowerCase();
  for (var i = 0; i < _preferredWifiPrefixes.length; i++) {
    if (lower.startsWith(_preferredWifiPrefixes[i]) ||
        lower.contains(_preferredWifiPrefixes[i])) {
      return i;
    }
  }
  return 100;
}

Future<List<String>> getLocalPrivateIpv4s() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    interfaces.sort(
      (a, b) => _interfacePriority(a.name).compareTo(_interfacePriority(b.name)),
    );

    final ips = <String>[];
    final seen = <String>{};
    for (final iface in interfaces) {
      final lower = iface.name.toLowerCase();
      if (_cellularOrVirtualPrefixes.any((p) => lower.startsWith(p))) {
        continue;
      }
      for (final addr in iface.addresses) {
        final ip = addr.address;
        if (_isPrivateIpv4(ip) && seen.add(ip)) {
          ips.add(ip);
        }
      }
    }
    return ips;
  } catch (_) {
    return const [];
  }
}

Future<String?> discoverViaUdpBroadcast(Duration timeout) async {
  RawDatagramSocket? socket;
  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;

    final completer = Completer<String?>();
    late StreamSubscription<RawSocketEvent> sub;
    sub = socket.listen(
      (event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket?.receive();
        if (datagram == null) return;
        final payload = utf8.decode(datagram.data, allowMalformed: true).trim();
        if (!payload.startsWith('SMARTSLEEP_ESP32:')) return;

        final announcedIp =
            payload.substring('SMARTSLEEP_ESP32:'.length).trim();
        final resolvedIp =
            _isPrivateIpv4(announcedIp) ? announcedIp : datagram.address.address;
        if (!completer.isCompleted && _isPrivateIpv4(resolvedIp)) {
          completer.complete(resolvedIp);
        }
      },
      onError: (_) {
        if (!completer.isCompleted) completer.complete(null);
      },
    );

    final probeBytes = utf8.encode('SMARTSLEEP_DISCOVER');
    final targets = <String>{'255.255.255.255'};
    final localIps = await getLocalPrivateIpv4s();
    for (final ip in localIps) {
      final parts = ip.split('.');
      if (parts.length == 4) {
        targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
      }
    }

    for (final target in targets) {
      try {
        socket.send(probeBytes, InternetAddress(target), 4210);
      } catch (_) {}
    }

    final result = await completer.future.timeout(
      timeout,
      onTimeout: () => null,
    );
    await sub.cancel();
    return result;
  } catch (_) {
    return null;
  } finally {
    socket?.close();
  }
}
