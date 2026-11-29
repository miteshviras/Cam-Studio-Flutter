import 'package:flutter_test/flutter_test.dart';

import 'package:cam_studio/core/network/network_utils.dart';

void main() {
  group('NetworkUtils.rankLocalIpAddresses', () {
    test('prefers Wi-Fi wlan0 over Android cellular, VPN, and link-local addresses', () {
      final ranked = NetworkUtils.rankLocalIpAddresses([
        (interfaceName: 'rmnet_data0', address: '10.91.42.18'),
        (interfaceName: 'v4-rmnet_data0', address: '192.0.0.2'),
        (interfaceName: 'tun0', address: '10.8.0.2'),
        (interfaceName: 'dummy0', address: '169.254.10.12'),
        (interfaceName: 'wlan0', address: '192.168.29.45'),
      ]);

      expect(ranked, ['192.168.29.45', '10.91.42.18', '10.8.0.2']);
    });

    test('prefers hotspot interface ap0/swlan0 over cellular carrier subnet', () {
      final ranked = NetworkUtils.rankLocalIpAddresses([
        (interfaceName: 'ccmni0', address: '100.88.12.4'),
        (interfaceName: 'ccmni1', address: '172.20.4.19'),
        (interfaceName: 'swlan0', address: '192.168.43.1'),
      ]);

      expect(ranked, ['192.168.43.1', '172.20.4.19']);
    });

    test('deprioritizes WSL / Hyper-V vEthernet adapter below real Wi-Fi', () {
      final ranked = NetworkUtils.rankLocalIpAddresses([
        (interfaceName: 'vEthernet (WSL (Hyper-V firewall))', address: '172.27.176.1'),
        (interfaceName: 'Wi-Fi', address: '192.168.29.8'),
      ]);

      expect(ranked, ['192.168.29.8', '172.27.176.1']);
    });
  });

  group('NetworkUtils.selectBestHostAddress', () {
    test('prefers IPv4 on same /24 Wi-Fi subnet over IPv6 and WSL adapter IPs', () {
      final chosen = NetworkUtils.selectBestHostAddress(
        const [
          'fe80::1c2b:3d4e:5f6a:7b8c',
          '172.27.176.1',
          '192.168.29.8',
        ],
        localIp: '192.168.29.45',
      );

      expect(chosen, '192.168.29.8');
    });

    test('prefers preferredTxtIp when localIp is unavailable', () {
      final chosen = NetworkUtils.selectBestHostAddress(
        const [
          '172.27.176.1',
          '192.168.29.8',
        ],
        preferredTxtIp: '192.168.29.8',
      );

      expect(chosen, '192.168.29.8');
    });

    test('ignores APIPA and loopback IPv4 addresses', () {
      final chosen = NetworkUtils.selectBestHostAddress(
        const [
          '127.0.0.1',
          '169.254.64.21',
          '192.168.29.8',
        ],
      );

      expect(chosen, '192.168.29.8');
    });
  });
}
