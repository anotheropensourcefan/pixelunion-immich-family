import 'dart:convert';

import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/services/pu_login.service.dart';

/// A PixelUnion server this device has signed into, with the parked session if any.
class PuSavedServer {
  final String host;
  final String serverUrl;
  final String serverEndpoint;
  final String? accessToken;
  final String? displayName;

  const PuSavedServer({
    required this.host,
    required this.serverUrl,
    required this.serverEndpoint,
    this.accessToken,
    this.displayName,
  });

  String get name => PuSavedServersService.displayName(this);

  /// Username / subdomain used by the manual PixelUnion login form.
  String get loginHost {
    const suffix = PuLoginService.allowedHostSuffix;
    if (host.endsWith(suffix) && host.length > suffix.length) {
      return host.substring(0, host.length - suffix.length);
    }
    return host;
  }

  PuSavedServer copyWith({
    String? host,
    String? serverUrl,
    String? serverEndpoint,
    String? accessToken,
    String? displayName,
    bool clearAccessToken = false,
  }) {
    return PuSavedServer(
      host: host ?? this.host,
      serverUrl: serverUrl ?? this.serverUrl,
      serverEndpoint: serverEndpoint ?? this.serverEndpoint,
      accessToken: clearAccessToken ? null : (accessToken ?? this.accessToken),
      displayName: displayName ?? this.displayName,
    );
  }

  Map<String, Object?> toJson() => {
    'host': host,
    'serverUrl': serverUrl,
    'serverEndpoint': serverEndpoint,
    'accessToken': accessToken,
    'displayName': displayName,
  };

  factory PuSavedServer.fromJson(Map<String, dynamic> json) {
    return PuSavedServer(
      host: (json['host'] as String? ?? '').toLowerCase(),
      serverUrl: json['serverUrl'] as String? ?? '',
      serverEndpoint: json['serverEndpoint'] as String? ?? '',
      accessToken: json['accessToken'] as String?,
      displayName: json['displayName'] as String?,
    );
  }
}

/// Local list of PixelUnion servers signed into on this device.
class PuSavedServersService {
  const PuSavedServersService._();

  static List<PuSavedServer> list() {
    final raw = Store.tryGet(StoreKey.puSavedServers);
    if (raw == null || raw.isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }
      return [
        for (final entry in decoded)
          if (entry is Map) PuSavedServer.fromJson(Map<String, dynamic>.from(entry)),
      ].where((server) => server.host.isNotEmpty && server.serverUrl.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(List<PuSavedServer> servers) {
    return Store.put(StoreKey.puSavedServers, jsonEncode([for (final server in servers) server.toJson()]));
  }

  static String? currentHost() {
    return hostFromUrl(Store.tryGet(StoreKey.serverUrl)) ?? hostFromUrl(Store.tryGet(StoreKey.serverEndpoint));
  }

  static String? hostFromUrl(String? url) {
    if (url == null || url.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    return uri.host.toLowerCase();
  }

  static String displayName(PuSavedServer server) {
    final friendly = server.displayName?.trim();
    if (friendly != null && friendly.isNotEmpty) {
      return friendly;
    }
    return server.loginHost;
  }

  /// Servers other than the one currently active.
  static List<PuSavedServer> otherServers() {
    final current = currentHost();
    return [
      for (final server in list())
        if (current == null || server.host != current) server,
    ];
  }

  static PuSavedServer? find(String host) {
    final normalized = host.toLowerCase();
    for (final server in list()) {
      if (server.host == normalized) {
        return server;
      }
    }
    return null;
  }

  /// Records the active session. Existing display names are kept.
  static Future<void> recordCurrentSession() async {
    final host = currentHost();
    final serverUrl = Store.tryGet(StoreKey.serverUrl);
    final serverEndpoint = Store.tryGet(StoreKey.serverEndpoint);
    final accessToken = Store.tryGet(StoreKey.accessToken);
    if (host == null || serverUrl == null || serverUrl.isEmpty || serverEndpoint == null || serverEndpoint.isEmpty) {
      return;
    }

    await upsert(
      PuSavedServer(host: host, serverUrl: serverUrl, serverEndpoint: serverEndpoint, accessToken: accessToken),
    );
  }

  static Future<void> upsert(PuSavedServer server) async {
    final servers = [...list()];
    final index = servers.indexWhere((entry) => entry.host == server.host);
    if (index >= 0) {
      final existing = servers[index];
      servers[index] = server.copyWith(displayName: server.displayName ?? existing.displayName);
    } else {
      servers.add(server);
    }
    await save(servers);
  }

  /// Accepts a PixelUnion subdomain, host, or https URL.
  static String? normalizeHost(String input) {
    var value = input.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }
    if (value.startsWith('https://')) {
      value = value.substring('https://'.length);
    } else if (value.startsWith('http://')) {
      value = value.substring('http://'.length);
    }
    value = value.split('/').first;
    if (value.contains(':')) {
      value = value.split(':').first;
    }
    if (!value.contains('.')) {
      value = '$value${PuLoginService.allowedHostSuffix}';
    }
    if (!PuLoginService.isAllowedHost(value)) {
      return null;
    }
    return value;
  }

  /// Adds a server by hand so it can be switched to before the first login.
  static Future<bool> addManual(String input, {String? displayName}) async {
    final host = normalizeHost(input);
    if (host == null) {
      return false;
    }

    await upsert(
      PuSavedServer(
        host: host,
        serverUrl: 'https://$host',
        serverEndpoint: 'https://$host/api',
        displayName: displayName,
      ),
    );
    return true;
  }

  /// Removes a saved server. The currently active server stays in the list.
  static Future<bool> remove(String host) async {
    final normalized = host.toLowerCase();
    if (normalized == currentHost()) {
      return false;
    }

    final servers = list().where((server) => server.host != normalized).toList();
    if (servers.length == list().length) {
      return false;
    }
    await save(servers);
    return true;
  }

  /// Sign-out keeps the server in the list and drops only its saved token.
  static Future<void> clearCurrentToken() async {
    final host = currentHost();
    if (host == null) {
      return;
    }

    final servers = [...list()];
    final index = servers.indexWhere((entry) => entry.host == host);
    if (index < 0) {
      return;
    }

    servers[index] = servers[index].copyWith(clearAccessToken: true);
    await save(servers);
  }
}
