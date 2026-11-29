import 'dart:io';

typedef NetworkAddressCandidate = ({String interfaceName, String address});

class NetworkUtils {
  static const List<String> _preferredInterfaceTokens = [
    'wlan',
    'swlan',
    'ap',
    'wifi',
    'wi-fi',
    'en',
    'eth',
  ];

  static const List<String> _deprioritizedInterfaceTokens = [
    'rmnet',
    'ccmni',
    'wwan',
    'pdp',
    'clat',
    'v4-',
    'tun',
    'tap',
    'wg',
    'ppp',
    'utun',
    'dummy',
    'sit',
    'docker',
    'br-',
    'veth',
    'vethernet',
    'wsl',
    'virbr',
    'vmnet',
    'vboxnet',
    'p2p',
  ];

  /// Returns local IPv4 addresses sorted from most likely Wi-Fi/Hotspot LAN to least likely.
  static Future<List<String>> getLocalIpAddresses() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );

      final candidates = <NetworkAddressCandidate>[];
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          candidates.add((interfaceName: interface.name, address: addr.address));
        }
      }
      return rankLocalIpAddresses(candidates);
    } catch (_) {}
    return const [];
  }

  /// Finds the preferred local IPv4 network address (prioritizing Wi-Fi / Hotspot over cellular / VPN).
  static Future<String?> getLocalIpAddress() async {
    final ips = await getLocalIpAddresses();
    return ips.firstOrNull;
  }

  /// Ranks local IPv4 candidates so Wi-Fi/Hotspot LAN addresses precede cellular, VPN, and virtual adapters.
  static List<String> rankLocalIpAddresses(List<NetworkAddressCandidate> candidates) {
    final scored = <({String ip, int score, int index})>[];
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final ip = _cleanIpv4(candidate.address);
      if (ip == null || !_isUsableLanIpv4(ip)) continue;

      final score = _interfaceScore(candidate.interfaceName) + _privateSubnetScore(ip);
      scored.add((ip: ip, score: score, index: i));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.index.compareTo(b.index);
    });

    final seen = <String>{};
    final result = <String>[];
    for (final entry in scored) {
      if (seen.add(entry.ip)) {
        result.add(entry.ip);
      }
    }
    return result;
  }

  /// Selects the best reachable host IP from mDNS resolved [hostAddresses],
  /// preferring IPv4 addresses on the same Wi-Fi subnet as [localIp].
  static String? selectBestHostAddress(
    List<String> hostAddresses, {
    String? localIp,
    String? preferredTxtIp,
  }) {
    final cleanLocalIp = localIp != null ? _cleanIpv4(localIp) : null;
    final cleanTxtIp = preferredTxtIp != null ? _cleanIpv4(preferredTxtIp) : null;

    final usableIpv4 = <String>[];
    for (final raw in hostAddresses) {
      final ipv4 = _cleanIpv4(raw);
      if (ipv4 != null && _isUsableLanIpv4(ipv4) && !usableIpv4.contains(ipv4)) {
        usableIpv4.add(ipv4);
      }
    }

    if (cleanTxtIp != null && _isUsableLanIpv4(cleanTxtIp) && !usableIpv4.contains(cleanTxtIp)) {
      usableIpv4.add(cleanTxtIp);
    }

    if (usableIpv4.isEmpty) {
      for (final raw in hostAddresses) {
        final trimmed = raw.trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
      return cleanTxtIp;
    }

    var bestIp = usableIpv4.first;
    var bestScore = -1;

    for (final ip in usableIpv4) {
      var score = _privateSubnetScore(ip);
      if (cleanLocalIp != null) {
        if (_samePrefix(ip, cleanLocalIp, octets: 3)) {
          score += 500;
        } else if (_samePrefix(ip, cleanLocalIp, octets: 2)) {
          score += 200;
        }
      }
      if (cleanTxtIp != null && ip == cleanTxtIp) {
        score += 100;
      }

      if (score > bestScore) {
        bestScore = score;
        bestIp = ip;
      }
    }

    return bestIp;
  }

  static int _interfaceScore(String interfaceName) {
    final name = interfaceName.toLowerCase().trim();
    if (_deprioritizedInterfaceTokens.any(name.contains)) {
      return -1000;
    }
    if (_preferredInterfaceTokens.any((token) => _matchesInterfaceToken(name, token))) {
      return 200;
    }
    return 0;
  }

  static bool _matchesInterfaceToken(String name, String token) {
    if (token == 'ap' || token == 'en' || token == 'eth') {
      return name == token ||
          (name.startsWith(token) && _isDigitOrSeparator(name[token.length]));
    }
    return name.contains(token);
  }

  static bool _isDigitOrSeparator(String ch) {
    final code = ch.codeUnitAt(0);
    return (code >= 48 && code <= 57) || ch == '_' || ch == '-' || ch == ' ';
  }

  static int _privateSubnetScore(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return 0;
    final a = int.tryParse(parts[0]) ?? -1;
    final b = int.tryParse(parts[1]) ?? -1;
    if (a == 192 && b == 168) return 60;
    if (a == 10) return 40;
    if (a == 172 && b >= 16 && b <= 31) return 20;
    return 0;
  }

  static String? _cleanIpv4(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.contains(':')) return null;
    final withoutZone = trimmed.split('%').first;
    final parsed = InternetAddress.tryParse(withoutZone);
    if (parsed == null || parsed.type != InternetAddressType.IPv4) return null;
    return parsed.address;
  }

  static bool _isUsableLanIpv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]) ?? -1;
    final b = int.tryParse(parts[1]) ?? -1;
    if (a == 0 || a == 127) return false; // Unspecified / loopback
    if (a == 169 && b == 254) return false; // Link-local APIPA
    if (a == 100 && b >= 64 && b <= 127) return false; // Carrier-grade NAT (100.64.0.0/10)
    if (a == 192 && b == 0 && parts[2] == '0') return false; // 464XLAT / IETF protocol (192.0.0.0/24)
    return true;
  }

  static bool _samePrefix(String a, String b, {required int octets}) {
    final pa = a.split('.');
    final pb = b.split('.');
    if (pa.length != 4 || pb.length != 4) return false;
    for (var i = 0; i < octets; i++) {
      if (pa[i] != pb[i]) return false;
    }
    return true;
  }
}
