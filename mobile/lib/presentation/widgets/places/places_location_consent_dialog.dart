import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/places_location_consent.dart';
import 'package:immich_mobile/generated/translations.g.dart';

Future<PlacesLocationConsentChoice> showPlacesLocationConsentDialog(BuildContext context) async {
  final choice = await showDialog<PlacesLocationConsentChoice>(
    context: context,
    builder: (context) => const PlacesLocationConsentDialog(),
  );
  return choice ?? PlacesLocationConsentChoice.refuse;
}

class PlacesLocationConsentDialog extends StatelessWidget {
  const PlacesLocationConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.places_location_consent_title),
      content: Text(context.t.places_location_consent_content),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(PlacesLocationConsentChoice.refuse),
          child: Text(context.t.places_location_consent_refuse),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(PlacesLocationConsentChoice.once),
          child: Text(context.t.places_location_consent_once),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(PlacesLocationConsentChoice.always),
          child: Text(context.t.places_location_consent_always),
        ),
      ],
    );
  }
}
