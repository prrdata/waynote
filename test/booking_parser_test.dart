import 'package:flutter_test/flutter_test.dart';
import 'package:waynote/engine/booking_parser.dart';

void main() {
  test('Parses explicitly shared flight confirmation locally', () {
    final auh = BookingShareParser.parse('Flight EY212 BOM -> AUH arrives 26 Dec 21:30');
    expect(auh?.destinationCity, 'Abu Dhabi');
    expect(auh?.packRegionId, 'ae-auh');
    expect(auh?.summary, contains('EY212'));

    final dxb = BookingShareParser.parse('Emirates EK501 landing DXB');
    expect(dxb?.destinationCity, 'Dubai');
    expect(dxb?.packRegionId, 'ae-dxb');
  });
}
