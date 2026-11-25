import 'dart:convert';

class ScannedHostInfo {
  final String host;
  final int port;
  final String otp;

  const ScannedHostInfo({
    required this.host,
    required this.port,
    this.otp = '',
  });

  bool get hasOtp => otp.trim().length >= 6;
  String get fullAddress => '$host:$port';

  /// Attempts to parse a scanned string into host, port, and OTP.
  /// Supports:
  /// 1. JSON: {"host":"192.168.29.8","port":3000,"otp":"888145"}
  /// 2. URL: http://192.168.29.8:3000/camera?otp=888145
  /// 3. URI: camstudio://connect?host=192.168.29.8&port=3000&otp=888145
  /// 4. Colon delimited: 192.168.29.8:3000:888145
  static ScannedHostInfo? tryParse(String rawInput) {
    final raw = rawInput.trim();
    if (raw.isEmpty) return null;

    // 1. JSON format
    if (raw.startsWith('{') && raw.endsWith('}')) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final host = map['host']?.toString().trim() ?? '';
        final port = int.tryParse(map['port']?.toString() ?? '') ?? 3000;
        final otp = map['otp']?.toString().trim() ?? '';
        if (host.isNotEmpty) {
          return ScannedHostInfo(host: host, port: port, otp: otp);
        }
      } catch (_) {}
    }

    // 2. URI / HTTP URL format
    try {
      final uri = Uri.tryParse(raw);
      if (uri != null && (uri.hasScheme || raw.contains('://') || raw.startsWith('http'))) {
        String host = uri.queryParameters['host'] ?? uri.host;
        int port = int.tryParse(uri.queryParameters['port'] ?? '') ??
            (uri.hasPort && uri.port != 0 ? uri.port : 3000);
        String otp = uri.queryParameters['otp']?.trim() ?? '';

        if (host.isNotEmpty) {
          return ScannedHostInfo(host: host, port: port, otp: otp);
        }
      }
    } catch (_) {}

    // 3. Colon-separated format (e.g. "192.168.29.8:3000:888145" or "192.168.29.8:3000")
    if (raw.contains(':')) {
      final parts = raw.split(':');
      if (parts.length >= 3) {
        final host = parts[0].trim();
        final port = int.tryParse(parts[1].trim()) ?? 3000;
        final otp = parts[2].trim();
        if (host.isNotEmpty) {
          return ScannedHostInfo(host: host, port: port, otp: otp);
        }
      } else if (parts.length == 2) {
        final host = parts[0].trim();
        final port = int.tryParse(parts[1].trim()) ?? 3000;
        if (host.isNotEmpty) {
          return ScannedHostInfo(host: host, port: port);
        }
      }
    }

    return null;
  }
}
