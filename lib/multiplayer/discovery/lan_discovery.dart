export 'lan_discovery_stub.dart' show LanDiscovery;
export 'lan_discovery_stub.dart'
    if (dart.library.io) 'lan_discovery_io.dart'
    show createLanDiscovery;
