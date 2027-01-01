import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/services/store.service.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';
import 'package:immich_mobile/widgets/settings/accessible_servers_settings.dart';

import '../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async {
    context = await PresentationContext.create();
    await StoreService.I.put(StoreKey.serverUrl, 'https://family.pixelunion.eu');
    await StoreService.I.put(StoreKey.serverEndpoint, 'https://family.pixelunion.eu/api');
    await StoreService.I.put(StoreKey.accessToken, 'token-a');
    await PuSavedServersService.recordCurrentSession();
  });

  tearDown(() async {
    await StoreService.I.delete(StoreKey.puSavedServers);
    await context.dispose();
  });

  testWidgets('adds and removes an accessible server by hand', (tester) async {
    await tester.pumpTestWidget(context, const AccessibleServersSettings());

    expect(find.widgetWithText(ListTile, 'family'), findsOneWidget);
    expect(find.textContaining('Current'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cabin');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('cabin'), findsOneWidget);
    expect(PuSavedServersService.find('cabin.pixelunion.eu'), isNotNull);
    expect(PuSavedServersService.otherServers().map((server) => server.host), ['cabin.pixelunion.eu']);

    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('cabin'), findsNothing);
    expect(PuSavedServersService.find('cabin.pixelunion.eu'), isNull);
    expect(PuSavedServersService.find('family.pixelunion.eu'), isNotNull);

    await tester.pump(const Duration(seconds: 4));
  });
}
