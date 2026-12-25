import 'package:fattafat/core/formatters.dart';
import 'package:fattafat/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

StoreStatus status({bool isOpen = true, bool openNow = true, bool rider = true}) => StoreStatus(
  isOpen: isOpen,
  opensAt: '09:00:00',
  closesAt: '23:00:00',
  minOrder: 0,
  contactNumber: '03001234567',
  openNow: openNow,
  riderAvailable: rider,
);

void main() {
  test('the opening word and time agree with the label (v1.5 section 1)', () {
    expect(urduOpensAt('09:00:00'), 'Subah 9 baje');
    expect(urduOpensAt('09:30:00'), 'Subah 9:30 baje');
    expect(urduOpensAt('04:00:00'), 'Subah 4 baje');
    expect(urduOpensAt('11:59:00'), 'Subah 11:59 baje');
    expect(urduOpensAt('12:00:00'), 'Dopahar 12 baje');
    expect(urduOpensAt('15:59:00'), 'Dopahar 3:59 baje');
    expect(urduOpensAt('16:00:00'), 'Shaam 4 baje');
    expect(urduOpensAt('17:00:00'), 'Shaam 5 baje');
    expect(urduOpensAt('18:59:00'), 'Shaam 6:59 baje');
    expect(urduOpensAt('19:00:00'), 'Raat 7 baje');
    expect(urduOpensAt('21:00:00'), 'Raat 9 baje');
    expect(urduOpensAt('00:00:00'), 'Raat 12 baje');
    expect(urduOpensAt('03:59:00'), 'Raat 3:59 baje');
  });

  test('one rule for ordering: closed wins over no rider', () {
    expect(status().ordering, Ordering.open);
    expect(status(openNow: false).ordering, Ordering.closedByHours);
    expect(status(isOpen: false, openNow: false).ordering, Ordering.closedByHand);
    expect(status(rider: false).ordering, Ordering.noRider);
    expect(status(openNow: false, rider: false).ordering, Ordering.closedByHours);
    expect(status(isOpen: false, openNow: false, rider: false).ordering, Ordering.closedByHand);
  });

  test('open pages ask again exactly when the hour is reached', () {
    final at = DateTime.utc(2026, 12, 25, 8, 59, 30);
    expect(untilNextChange('09:00:00', '23:00:00', at), const Duration(seconds: 30));
    expect(untilNextChange('09:00:00', '23:00:00', DateTime.utc(2026, 12, 25, 22, 0)), const Duration(hours: 1));
    expect(
      untilNextChange('09:00:00', '23:00:00', DateTime.utc(2026, 12, 25, 23, 30)),
      const Duration(hours: 9, minutes: 30),
    );
    expect(untilNextChange('09:00:00', '23:00:00', DateTime.utc(2026, 12, 25, 9, 0)), const Duration(hours: 14));
  });
}
