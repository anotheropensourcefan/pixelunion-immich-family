import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/db/main/database.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/services/store.service.dart';
import 'package:immich_mobile/infrastructure/repositories/store.repository.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';

void main() {
  late Drift db;

  setUpAll(() async {
    db = Drift(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
    await StoreService.init(storeRepository: StoreRepository(db), listenUpdates: false);
  });

  tearDown(() async {
    await StoreService.I.delete(StoreKey.puSavedServers);
    await StoreService.I.delete(StoreKey.serverUrl);
    await StoreService.I.delete(StoreKey.serverEndpoint);
    await StoreService.I.delete(StoreKey.accessToken);
  });

  tearDownAll(() async {
    // Keep the in-memory database open: other widget tests reuse StoreService.
  });

  Future<void> putSession({required String host, required String token}) async {
    await StoreService.I.put(StoreKey.serverUrl, 'https://$host');
    await StoreService.I.put(StoreKey.serverEndpoint, 'https://$host/api');
    await StoreService.I.put(StoreKey.accessToken, token);
  }

  test('uses the PixelUnion subdomain as the display name', () {
    const server = PuSavedServer(
      host: 'family.pixelunion.eu',
      serverUrl: 'https://family.pixelunion.eu',
      serverEndpoint: 'https://family.pixelunion.eu/api',
    );

    expect(PuSavedServersService.displayName(server), 'family');
    expect(server.loginHost, 'family');
  });

  test('keeps a stored friendly display name', () {
    const server = PuSavedServer(
      host: 'family.pixelunion.eu',
      serverUrl: 'https://family.pixelunion.eu',
      serverEndpoint: 'https://family.pixelunion.eu/api',
      displayName: 'Home',
    );

    expect(PuSavedServersService.displayName(server), 'Home');
  });

  test('records the current session and lists the other saved servers', () async {
    await putSession(host: 'family.pixelunion.eu', token: 'token-a');
    await PuSavedServersService.recordCurrentSession();

    await putSession(host: 'cabin.pixelunion.eu', token: 'token-b');
    await PuSavedServersService.recordCurrentSession();

    expect(PuSavedServersService.list().map((server) => server.host), ['family.pixelunion.eu', 'cabin.pixelunion.eu']);
    expect(PuSavedServersService.otherServers().map((server) => server.host), ['family.pixelunion.eu']);
    expect(PuSavedServersService.find('cabin.pixelunion.eu')?.accessToken, 'token-b');
  });

  test('upsert keeps a stored display name', () async {
    await PuSavedServersService.upsert(
      const PuSavedServer(
        host: 'family.pixelunion.eu',
        serverUrl: 'https://family.pixelunion.eu',
        serverEndpoint: 'https://family.pixelunion.eu/api',
        accessToken: 'old',
        displayName: 'Home',
      ),
    );
    await PuSavedServersService.upsert(
      const PuSavedServer(
        host: 'family.pixelunion.eu',
        serverUrl: 'https://family.pixelunion.eu',
        serverEndpoint: 'https://family.pixelunion.eu/api',
        accessToken: 'new',
      ),
    );

    final saved = PuSavedServersService.find('family.pixelunion.eu');
    expect(saved?.accessToken, 'new');
    expect(saved?.displayName, 'Home');
  });

  test('adds and removes accessible servers by hand', () async {
    await putSession(host: 'family.pixelunion.eu', token: 'token-a');
    await PuSavedServersService.recordCurrentSession();

    expect(await PuSavedServersService.addManual('cabin'), isTrue);
    expect(PuSavedServersService.find('cabin.pixelunion.eu')?.serverUrl, 'https://cabin.pixelunion.eu');
    expect(PuSavedServersService.find('cabin.pixelunion.eu')?.accessToken, isNull);
    expect(PuSavedServersService.otherServers().map((server) => server.host), ['cabin.pixelunion.eu']);

    expect(await PuSavedServersService.addManual('not a host'), isFalse);
    expect(await PuSavedServersService.remove('family.pixelunion.eu'), isFalse);
    expect(await PuSavedServersService.remove('cabin.pixelunion.eu'), isTrue);
    expect(PuSavedServersService.find('cabin.pixelunion.eu'), isNull);
    expect(PuSavedServersService.list(), hasLength(1));
  });

  test('normalizes a PixelUnion subdomain, host, or URL', () {
    expect(PuSavedServersService.normalizeHost('cabin'), 'cabin.pixelunion.eu');
    expect(PuSavedServersService.normalizeHost('Cabin.pixelunion.eu'), 'cabin.pixelunion.eu');
    expect(PuSavedServersService.normalizeHost('https://cabin.pixelunion.eu/api'), 'cabin.pixelunion.eu');
    expect(PuSavedServersService.normalizeHost('example.com'), isNull);
  });

  test('sign-out clears only the current server token', () async {
    await putSession(host: 'family.pixelunion.eu', token: 'token-a');
    await PuSavedServersService.recordCurrentSession();
    await putSession(host: 'cabin.pixelunion.eu', token: 'token-b');
    await PuSavedServersService.recordCurrentSession();

    await PuSavedServersService.clearCurrentToken();

    expect(PuSavedServersService.find('cabin.pixelunion.eu')?.accessToken, isNull);
    expect(PuSavedServersService.find('family.pixelunion.eu')?.accessToken, 'token-a');
    expect(PuSavedServersService.list(), hasLength(2));
  });
}
