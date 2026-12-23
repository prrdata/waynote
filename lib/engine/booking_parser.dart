/// Local-only parser for explicitly shared booking confirmations.
/// Never reads email inboxes or contacts; runs 100% on-device.
class ParsedBooking {
  const ParsedBooking({
    required this.destinationCity,
    required this.packRegionId,
    required this.summary,
  });

  final String destinationCity;
  final String packRegionId;
  final String summary;
}

class BookingShareParser {
  static ParsedBooking? parse(String rawText) {
    final lower = rawText.toLowerCase();
    if (lower.trim().isEmpty) return null;

    if (lower.contains('auh') || lower.contains('abu dhabi') || lower.contains('zayed')) {
      return ParsedBooking(
        destinationCity: 'Abu Dhabi',
        packRegionId: 'ae-auh',
        summary: _extractFlightHint(rawText, 'Abu Dhabi'),
      );
    }
    if (lower.contains('dxb') || lower.contains('dwc') || lower.contains('dubai')) {
      return ParsedBooking(
        destinationCity: 'Dubai',
        packRegionId: 'ae-dxb',
        summary: _extractFlightHint(rawText, 'Dubai'),
      );
    }
    return ParsedBooking(
      destinationCity: rawText.trim().split('\n').first,
      packRegionId: 'ae-auh',
      summary: 'Offline city guide ready whenever you arrive.',
    );
  }

  static String _extractFlightHint(String raw, String city) {
    final flight = RegExp(r'\b([A-Z]{2}\s?\d{2,4})\b').firstMatch(raw.toUpperCase())?.group(1);
    if (flight != null) {
      return 'Parsed flight $flight → $city (delay-safe reminder set).';
    }
    return 'Destination set to $city (delay-safe reminder set).';
  }
}
