import 'dart:async';
import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants.dart';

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

  final Map<String, DiscoveredHost> _discoveredHosts = {};

  bool get isSearching => _isSearching;
  List<DiscoveredHost> get hosts => _discoveredHosts.values.toList();

  Future<void> startDiscovery() async {
    if (_isSearching) return;

    _discoveredHosts.clear();
    notifyListeners();

    try {
      _discovery = BonsoirDiscovery(type: AppConstants.bonsoirServiceType);
      await _discovery!.initialize();

      _subscription = _discovery!.eventStream?.listen((event) {
        if (event is BonsoirDiscoveryServiceFoundEvent) {
          try {
            _discovery!.serviceResolver.resolveService(event.service);
          } catch (_) {}
        } else if (event is BonsoirDiscoveryServiceResolvedEvent) {
          final service = event.service;
          final hostIp = service.hostAddress;
          if (hostIp != null) {
            final host = DiscoveredHost(
              name: service.name,
              host: hostIp,
              port: service.port,
            );
            _discoveredHosts[service.name] = host;
            notifyListeners();
          }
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
