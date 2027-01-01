enum PlacesLocationConsentChoice { once, always, refuse }

class PlacesLocationConsent {
  const PlacesLocationConsent._();

  static bool canSortByClosest({required bool allTime, required bool sessionOnce}) {
    return allTime || sessionOnce;
  }
}
