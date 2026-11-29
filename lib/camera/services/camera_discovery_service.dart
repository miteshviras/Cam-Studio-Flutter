import 'dart:async';
import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants.dart';
import '../../core/network/network_utils.dart';

class DiscoveredHost {
  final String name;
  final String host;
  final int port;

  const DiscoveredHost({
    required this.name,
    required this.host,
    required this.port,
  });

  String get address => '$host:$port';
}

class CameraDiscoveryService extends ChangeNotifier {
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;
  bool _isSearching = false;
  String? _localIp;

  final Map<String, DiscoveredHost> _discoveredHosts = {};

  bool get isSearching => _isSearching;
  List<DiscoveredHost> get hosts => _discoveredHosts.values.toList();

  Future<void> startDiscovery() async {
    if (_isSearching) return;

    _discoveredHosts.clear();
    notifyListeners();

    try {
      _localIp = await NetworkUtils.getLocalIpAddress();
      _discovery = BonsoirDiscovery(type: AppConstants.bonsoirServiceType);
      await _discovery!.initialize();

      _subscription = _discovery!.eventStream?.listen((event) {
        if (event is BonsoirDiscoveryServiceFoundEvent) {
          try {
            _discovery!.serviceResolver.resolveService(event.service);
          } catch (_) {}
        } else if (event is BonsoirDiscoveryServiceResolvedEvent) {
          _recordService(event.service);
        } else if (event is BonsoirDiscoveryServiceUpdatedEvent) {
          _recordService(event.service);
        } else if (event is BonsoirDiscoveryServiceLostEvent) {
          _discoveredHosts.remove(event.service.name);
          notifyListeners();
        }
      });

      await _discovery!.start();
      _isSearching = true;
      notifyListeners();
    } catch (e) {
      _isSearching = false;
      debugPrint('Bonsoir camera discovery error: $e');
    }
  }

  void _recordService(BonsoirService service) {
    final bestIp = NetworkUtils.selectBestHostAddress(
      service.hostAddresses,
      localIp: _localIp,
      preferredTxtIp: service.attributes['hostIp'],
    );
    if (bestIp != null && service.port > 0) {
      _discoveredHosts[service.name] = DiscoveredHost(
        name: service.name,
        host: bestIp,
        port: service.port,
      );
      notifyListeners();
    }
  }

  Future<void> stopDiscovery() async {
    if (!_isSearching) return;
    try {
      await _subscription?.cancel();
      _subscription = null;
      await _discovery?.stop();
    } catch (_) {}
    _discovery = null;
    _isSearching = false;
    notifyListeners();
  }
}
