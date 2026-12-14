import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Resolves the phone's current local (LAN) IPv4 address — the address
/// assigned by the Wi-Fi router when acting as a Wi-Fi client, or the
/// access-point address when the phone itself is hosting a Wi-Fi hotspot.
///
/// Wi-Fi (client or hotspot) is mandatory for this app: other devices on the
/// same physical network need to reach the phone directly, which is never
/// possible over cellular data alone. [getLocalIPv4Address] returns `null`
/// whenever that precondition isn't met, and callers must treat `null` as a
/// hard "cannot start" signal — never fall back to any other address.
///
/// In particular: Android cellular (mobile data) connections are frequently
/// assigned a private-range address (10.x.x.x) via carrier-grade NAT, which
/// is indistinguishable from a real LAN address by IP range alone. We
/// therefore never trust "is this address in a private range?" in isolation
/// — we combine it with [Connectivity] (to know the active connection type)
/// and the *name* of the interface the address came from (to identify the
/// phone's own Wi-Fi radio, whether in client or access-point mode).
///
/// Note on hotspot detection: `connectivity_plus` reports the *device's*
/// active connection type, and while the phone is hosting a hotspot (rather
/// than connecting to someone else's Wi-Fi) it commonly reports
/// [ConnectivityResult.none] — the phone isn't itself joined to a network.
/// There is no separate "hotspot active" signal exposed by the package, so
/// hotspot mode is detected here by finding a private-range IPv4 address
/// bound to an interface whose name matches the phone's Wi-Fi radio (see
/// [_wifiInterfaceNamePrefixes]) regardless of what `connectivity_plus`
/// reports — that check runs unconditionally, before we ever look at the
/// mandatory-Wi-Fi gate below.
class NetworkService {
  NetworkService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  /// Interface name prefixes that correspond to the phone's own Wi-Fi radio,
  /// whether acting as a Wi-Fi client or as an access point:
  ///   - `wlan` — the near-universal Android Wi-Fi client interface
  ///     (`wlan0`), and on some OEMs/Android versions also reused for
  ///     AP mode.
  ///   - `ap`   — a common AP-mode interface name (`ap0`) used by several
  ///     OEMs when the phone is hosting a hotspot.
  ///   - `swlan` — another AP-mode naming pattern seen on some chipsets
  ///     (e.g. `swlan0`).
  ///
  /// Deliberately excludes cellular radio interface names (`rmnet*`,
  /// `ccmni*`, `rmnet_data*`, etc.), loopback, VPN tunnels, and USB
  /// tethering interfaces — matching by prefix here (rather than treating
  /// any private-range address as good enough) is what prevents a
  /// carrier-grade-NAT cellular address from ever being mistaken for a LAN
  /// address.
  static const _wifiInterfaceNamePrefixes = ['wlan', 'ap', 'swlan'];

  /// Returns the best LAN IPv4 address for this device, or `null` if Wi-Fi
  /// (client or hotspot) isn't active/usable — e.g. the device is on
  /// cellular data only, fully offline, or Wi-Fi is still associating.
  Future<String?> getLocalIPv4Address() async {
    List<ConnectivityResult> connectivity;
    try {
      connectivity = await _connectivity.checkConnectivity();
    } on Exception {
      // If connectivity_plus itself fails for some reason, don't let that
      // sink the whole lookup — fall through and decide purely from
      // interface data below.
      connectivity = const [ConnectivityResult.none];
    }

    final isWifiClient = connectivity.contains(ConnectivityResult.wifi);
    final isMobile = connectivity.contains(ConnectivityResult.mobile);

    List<NetworkInterface> interfaces;
    try {
      interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
    } on SocketException {
      // No network interfaces accessible (airplane mode, permissions, etc).
      return null;
    }

    final wifiInterfaceAddresses = <String>[];
    final otherPrivateAddresses = <String>[];

    for (final interface in interfaces) {
      final isWifiNamed = _wifiInterfaceNamePrefixes.any(
        (prefix) => interface.name.toLowerCase().startsWith(prefix),
      );

      for (final address in interface.addresses) {
        if (address.type != InternetAddressType.IPv4) continue;
        if (address.isLoopback) continue;
        // Link-local addresses (169.254.x.x) mean no real DHCP/AP lease was
        // obtained (e.g. Wi-Fi still associating) — not usable.
        if (address.address.startsWith('169.254.')) continue;
        if (!_isPrivateLanAddress(address.address)) continue;

        if (isWifiNamed) {
          wifiInterfaceAddresses.add(address.address);
        } else {
          otherPrivateAddresses.add(address.address);
        }
      }
    }

    // Confident case: a private-range address is bound to an interface we
    // recognize as the phone's own Wi-Fi radio. This covers both a normal
    // Wi-Fi client connection (wlan0) and the phone hosting a hotspot
    // (ap0/swlan0/wlan0 in AP mode) — the latter regardless of what
    // connectivity_plus reports, since it often reports "none" while
    // hotspot-hosting.
    if (wifiInterfaceAddresses.isNotEmpty) {
      return wifiInterfaceAddresses.first;
    }

    // No recognized Wi-Fi/AP interface carried a usable address. If the
    // device is confirmed to be on cellular data (and not Wi-Fi), the
    // mandatory Wi-Fi-or-hotspot precondition is not met — never fall back
    // to a cellular-sourced private address here, even though it may be
    // indistinguishable from a LAN address by IP range alone.
    if (isMobile && !isWifiClient) {
      return null;
    }

    // Unusual OEM naming fallback: connectivity_plus confirms Wi-Fi is the
    // active connection, but no interface matched a known Wi-Fi/AP naming
    // pattern. Trust the private-range heuristic here since we already know
    // the active connection type is Wi-Fi, not cellular.
    if (isWifiClient && otherPrivateAddresses.isNotEmpty) {
      return otherPrivateAddresses.first;
    }

    // Otherwise: no Wi-Fi/AP interface found, and connectivity_plus doesn't
    // confirm Wi-Fi is active either (e.g. genuinely offline, or an
    // unrecognized hotspot naming scheme with connectivity reporting
    // "none") — treat the mandatory Wi-Fi/hotspot precondition as unmet
    // rather than guessing.
    return null;
  }

  bool _isPrivateLanAddress(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((o) => o == null)) return false;

    final a = octets[0]!;
    final b = octets[1]!;

    if (a == 10) return true; // 10.0.0.0/8
    if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12
    if (a == 192 && b == 168) return true; // 192.168.0.0/16
    return false;
  }
}
