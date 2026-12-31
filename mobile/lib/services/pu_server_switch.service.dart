import 'dart:convert';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/infrastructure/repositories/network.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/sync_stream.repository.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:immich_mobile/providers/background_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_mobile/providers/websocket.provider.dart';
import 'package:immich_mobile/services/api.service.dart';
import 'package:immich_mobile/services/background_upload.service.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';
import 'package:immich_mobile/services/secure_storage.service.dart';
import 'package:immich_mobile/services/widget.service.dart';
import 'package:logging/logging.dart';
import 'package:openapi/api.dart';

enum PuServerSwitchResult { switched, needsLogin }

class PuSessionSnapshot {
  final String? serverUrl;
  final String? serverEndpoint;
  final String? accessToken;
  final UserDto? currentUser;

  const PuSessionSnapshot({this.serverUrl, this.serverEndpoint, this.accessToken, this.currentUser});

  factory PuSessionSnapshot.capture() {
    return PuSessionSnapshot(
      serverUrl: Store.tryGet(StoreKey.serverUrl),
      serverEndpoint: Store.tryGet(StoreKey.serverEndpoint),
      accessToken: Store.tryGet(StoreKey.accessToken),
      currentUser: Store.tryGet(StoreKey.currentUser),
    );
  }
}

final puServerSwitchServiceProvider = Provider((ref) => PuServerSwitchService(ref));

/// Parks the current PixelUnion session and restores another saved server.
class PuServerSwitchService {
  PuServerSwitchService(this._ref);

  final Ref _ref;
  final _log = Logger('PuServerSwitchService');

  PuSessionSnapshot? _pendingLoginSnapshot;
  bool resetRemoteBeforeNextAuth = false;

  bool get hasPendingSwitchLogin => _pendingLoginSnapshot != null;

  /// Tries to restore [server]'s parked token. The current session is left intact when login is needed.
  Future<PuServerSwitchResult> switchTo(PuSavedServer server) async {
    await PuSavedServersService.recordCurrentSession();
    final current = PuSessionSnapshot.capture();

    final token = server.accessToken;
    if (token == null || token.isEmpty) {
      return PuServerSwitchResult.needsLogin;
    }

    var stoppedWork = false;
    try {
      await _applySession(
        serverUrl: server.serverUrl,
        serverEndpoint: server.serverEndpoint.isNotEmpty ? server.serverEndpoint : server.serverUrl,
        accessToken: token,
      );

      final valid = await _isTokenValid();
      if (!valid) {
        await _restoreSession(current);
        return PuServerSwitchResult.needsLogin;
      }

      await _stopActiveWork();
      stoppedWork = true;
      await _activateRestoredSession(token);
      return PuServerSwitchResult.switched;
    } catch (error, stackTrace) {
      _log.warning('Could not restore session for ${server.host}', error, stackTrace);
      await _restoreSession(current);
      if (stoppedWork) {
        _ref.read(websocketProvider.notifier).connect();
      }
      return PuServerSwitchResult.needsLogin;
    }
  }

  /// Snapshot the current session so a cancelled switch-login can restore it.
  void beginSwitchLogin() {
    _pendingLoginSnapshot ??= PuSessionSnapshot.capture();
    resetRemoteBeforeNextAuth = true;
  }

  Future<void> cancelSwitchLogin() async {
    resetRemoteBeforeNextAuth = false;
    final snapshot = _pendingLoginSnapshot;
    _pendingLoginSnapshot = null;
    if (snapshot == null) {
      return;
    }
    await _restoreSession(snapshot);
    _ref.read(websocketProvider.notifier).connect();
  }

  void completeSwitchLogin() {
    _pendingLoginSnapshot = null;
    resetRemoteBeforeNextAuth = false;
  }

  /// Called from [saveAuthInfo] after a switch-login so the previous server's remote cache is dropped.
  Future<void> prepareIncomingSessionIfNeeded() async {
    if (!resetRemoteBeforeNextAuth) {
      return;
    }
    resetRemoteBeforeNextAuth = false;
    _pendingLoginSnapshot = null;
    await _stopActiveWork();
    await _resetRemoteSession();
  }

  Future<bool> _isTokenValid() async {
    try {
      final res = await _ref.read(apiServiceProvider).authenticationApi.validateAccessToken();
      return res != null && res.authStatus == true;
    } on ApiException catch (error) {
      if (error.code == 401) {
        return false;
      }
      rethrow;
    }
  }

  Future<void> _activateRestoredSession(String accessToken) async {
    await _ref.read(secureStorageServiceProvider).delete(kSecuredPinCode);
    await _resetRemoteSession();

    final endpoint = Store.get(StoreKey.serverEndpoint);
    final headerMap = _ref.read(appConfigProvider).network.customHeaders;
    final customHeaders = headerMap.isEmpty ? null : jsonEncode(headerMap);
    await _ref.read(widgetServiceProvider).writeCredentials(endpoint, accessToken, customHeaders);
  }

  Future<void> _stopActiveWork() async {
    await _ref.read(backgroundSyncProvider).cancel();
    await _ref.read(backgroundUploadServiceProvider).cancel();
    _ref.read(foregroundUploadServiceProvider).cancel();
    _ref.read(websocketProvider.notifier).disconnect();
  }

  Future<void> _resetRemoteSession() async {
    await SyncStreamRepository(_ref.read(driftProvider)).reset();
    await Store.delete(StoreKey.currentUser);
  }

  Future<void> _applySession({
    required String serverUrl,
    required String serverEndpoint,
    required String? accessToken,
  }) async {
    await Store.put(StoreKey.serverUrl, serverUrl);
    await Store.put(StoreKey.serverEndpoint, serverEndpoint);
    if (accessToken != null && accessToken.isNotEmpty) {
      await Store.put(StoreKey.accessToken, accessToken);
    } else {
      await Store.delete(StoreKey.accessToken);
    }

    final apiService = _ref.read(apiServiceProvider);
    apiService.setEndpoint(serverEndpoint);
    await NetworkRepository.setHeaders(ApiService.getRequestHeaders(), ApiService.getServerUrls(), token: accessToken);
    await apiService.updateHeaders();
  }

  Future<void> _restoreSession(PuSessionSnapshot snapshot) async {
    if (snapshot.serverUrl != null) {
      await Store.put(StoreKey.serverUrl, snapshot.serverUrl!);
    }
    if (snapshot.serverEndpoint != null) {
      await Store.put(StoreKey.serverEndpoint, snapshot.serverEndpoint!);
      _ref.read(apiServiceProvider).setEndpoint(snapshot.serverEndpoint!);
    }
    if (snapshot.accessToken != null) {
      await Store.put(StoreKey.accessToken, snapshot.accessToken!);
    } else {
      await Store.delete(StoreKey.accessToken);
    }
    if (snapshot.currentUser != null) {
      await Store.put(StoreKey.currentUser, snapshot.currentUser!);
    }

    await NetworkRepository.setHeaders(
      ApiService.getRequestHeaders(),
      ApiService.getServerUrls(),
      token: snapshot.accessToken,
    );
    await _ref.read(apiServiceProvider).updateHeaders();
  }
}
