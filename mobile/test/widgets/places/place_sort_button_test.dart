import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/presentation/widgets/places/place_sort_button.widget.dart';
import 'package:immich_mobile/services/places_location.service.dart';

import '../../unit/presentation/presentation_context.dart';

class _FakeLocation extends PlacesLocationService {
  const _FakeLocation(this.point);

  final GeoPoint? point;

  @override
  Future<GeoPoint?> currentLocation() async => point;
}

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  Future<void> pumpButton(WidgetTester tester, {GeoPoint? location}) {
    return tester.pumpTestWidget(
      context,
      PlaceSortButton(locationService: _FakeLocation(location)),
    );
  }

  testWidgets('offers closest, newest photo, and item count', (tester) async {
    await pumpButton(tester);

    expect(find.text('Newest photo'), findsOneWidget);

    await tester.tap(find.text('Newest photo'));
    await tester.pumpAndSettle();

    expect(find.text('Closest'), findsOneWidget);
    expect(find.text('Item count'), findsOneWidget);
    expect(find.text('Newest photo'), findsWidgets);
  });

  testWidgets('refusing location consent keeps the previous sort', (tester) async {
    await pumpButton(tester, location: const GeoPoint(latitude: 48.85, longitude: 2.35));

    await tester.tap(find.text('Newest photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Closest'));
    await tester.pumpAndSettle();

    expect(find.text('Location for closest places'), findsOneWidget);
    await tester.tap(find.text('Refuse'));
    await tester.pumpAndSettle();

    expect(SettingsRepository.instance.appConfig.library.placeSortMode, PlaceSortMode.newestPhoto);
    expect(find.text('Newest photo'), findsOneWidget);
  });

  testWidgets('one-time consent allows closest for this session', (tester) async {
    await pumpButton(tester, location: const GeoPoint(latitude: 48.85, longitude: 2.35));

    await tester.tap(find.text('Newest photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Closest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('One time'));
    await tester.pumpAndSettle();

    expect(SettingsRepository.instance.appConfig.library.placeSortMode, PlaceSortMode.closest);
    expect(SettingsRepository.instance.appConfig.library.placesLocationAllTime, isFalse);
    expect(find.text('Closest'), findsOneWidget);
  });

  testWidgets('all-time consent allows closest and stores the choice', (tester) async {
    await pumpButton(tester, location: const GeoPoint(latitude: 48.85, longitude: 2.35));

    await tester.tap(find.text('Newest photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Closest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();

    expect(SettingsRepository.instance.appConfig.library.placeSortMode, PlaceSortMode.closest);
    expect(SettingsRepository.instance.appConfig.library.placesLocationAllTime, isTrue);
    expect(find.text('Closest'), findsOneWidget);
  });
}
