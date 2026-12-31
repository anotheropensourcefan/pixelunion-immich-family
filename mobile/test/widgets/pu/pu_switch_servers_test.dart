import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/services/pu_saved_servers.service.dart';
import 'package:immich_mobile/widgets/common/app_bar_dialog/app_bar_switch_servers.dart';

import '../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async {
    context = await PresentationContext.create();
  });

  tearDown(() async {
    await context.dispose();
  });

  const family = PuSavedServer(
    host: 'family.pixelunion.eu',
    serverUrl: 'https://family.pixelunion.eu',
    serverEndpoint: 'https://family.pixelunion.eu/api',
    accessToken: 'token-a',
  );
  const cabin = PuSavedServer(
    host: 'cabin.pixelunion.eu',
    serverUrl: 'https://cabin.pixelunion.eu',
    serverEndpoint: 'https://cabin.pixelunion.eu/api',
    accessToken: 'token-b',
  );

  testWidgets('shows a switch row for each other saved server', (tester) async {
    PuSavedServer? tapped;

    await tester.pumpTestWidget(
      context,
      Column(
        children: [
          AppBarSwitchServers(servers: const [cabin], onSwitch: (server) => tapped = server),
          const ListTile(title: Text('Sign Out')),
        ],
      ),
    );

    expect(find.text('Switch to cabin'), findsOneWidget);
    expect(find.text('Switch to family'), findsNothing);
    expect(find.text('Sign Out'), findsOneWidget);

    final switchOffset = tester.getTopLeft(find.text('Switch to cabin'));
    final signOutOffset = tester.getTopLeft(find.text('Sign Out'));
    expect(switchOffset.dy, lessThan(signOutOffset.dy));

    await tester.tap(find.text('Switch to cabin'));
    await tester.pump();
    expect(tapped?.host, cabin.host);
    expect(family.host, isNot(cabin.host));
  });

  testWidgets('hides the switch list when there is no other server', (tester) async {
    await tester.pumpTestWidget(context, const AppBarSwitchServers(servers: [], onSwitch: _noop));

    expect(find.textContaining('Switch to'), findsNothing);
  });
}

void _noop(PuSavedServer _) {}
