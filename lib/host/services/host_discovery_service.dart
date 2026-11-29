import 'dart:io';
import 'package:bonsoir/bonsoir.dart';
import '../../core/constants.dart';

class HostDiscoveryService {
  BonsoirBroadcast? _broadcast;
  bool _isBroadcasting = false;

  bool get isBroadcasting => _isBroadcasting;

  Future<void> startBroadcast({
    int port = AppConstants.defaultPort,
    String? hostIp,
  }) async {
    if (_isBroadcasting) return;

    try {
      final service = BonsoirService(
        name: AppConstants.bonsoirServiceName,
        type: AppConstants.bonsoirServiceType,
        port: port,
        attributes: {
          ...BonsoirService.defaultAttributes,
          'hostIp': ?hostIp,
        },
      );

      _broadcast = BonsoirBroadcast(service: service);
      await _broadcast!.initialize();
      await _broadcast!.start();
      _isBroadcasting = true;
    } catch (e) {
      // On platforms/networks where mDNS broadcast fails, direct IP fallback handles connection
      _isBroadcasting = false;
      stderr.writeln('Bonsoir broadcast warning: $e');
    }
  }

  Future<void> stopBroadcast() async {
    if (!_isBroadcasting) return;
    try {
      await _broadcast?.stop();
    } catch (_) {}
    _broadcast = null;
    _isBroadcasting = false;
  }
}
