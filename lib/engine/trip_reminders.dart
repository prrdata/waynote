/// Delay-resilient reminder wording for Trip Mode.
/// Never claims "You just landed!" or quotes an arrival clock time that breaks if delayed.
class TripReminderCopy {
  static String titleFor(String city) => 'Whenever you land in $city';

  static String bodyFor({required String city, required bool packReady}) {
    if (packReady) {
      return 'Your offline $city guide is ready whenever you arrive — no rush.';
    }
    return 'Connect to Wi-Fi when you can to grab the $city pack for quiet offline notes.';
  }
}
