import 'package:fattafat/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('phone numbers', () {
    test('every common way of typing a number becomes one format', () {
      for (final input in ['0300-1234567', '+92 300 1234567', '92 300 1234567', '0092 300 1234567', '0300 123 4567']) {
        expect(normalizePhone(input), '03001234567', reason: input);
      }
    });

    test('only Pakistani mobile numbers are valid', () {
      expect(isValidPhone('0300 1234567'), isTrue);
      expect(isValidPhone('+92 300 1234567'), isTrue);
      expect(isValidPhone('0300 123456'), isFalse);
      expect(isValidPhone('0511234567'), isFalse);
      expect(isValidPhone(''), isFalse);
    });

    test('display, call and WhatsApp formats', () {
      expect(displayPhone('03085162578'), '0308 5162578');
      expect(internationalPhone('0308-5162578'), '+923085162578');
      expect(waPhone('+92 308 5162578'), '923085162578');
    });
  });

  test('prices', () {
    expect(formatPrice(1240), 'Rs 1,240');
    expect(formatPrice(60), 'Rs 60');
    expect(formatPrice(99.5), 'Rs 99.50');
  });

  test('opening hours', () {
    expect(formatTimeOfDay('18:00:00'), '6:00 PM');
    expect(formatTimeOfDay('00:30:00'), '12:30 AM');
    expect(formatTimeOfDay('12:05:00'), '12:05 PM');
  });

  test('Pakistan time is UTC+5', () {
    final t = DateTime.utc(2026, 12, 22, 20, 30);
    expect(isoDay(toPk(t)), '2026-12-23');
    expect(formatClock(t), '1:30 AM');
  });

  test('waiting timer', () {
    expect(formatWait(const Duration(minutes: 3, seconds: 5)), '3m 05s');
    expect(formatWait(const Duration(hours: 1, minutes: 4)), '1h 4m');
  });

  group('phone fields', () {
    test('keep digits only, at most 11', () {
      expect(phoneDigits('ABC'), '');
      expect(phoneDigits('0300 1234567'), '03001234567');
      expect(phoneDigits('0300-1234567'), '03001234567');
      expect(phoneDigits('030012345678'), '03001234567');
      expect(phoneDigits('0300123456789012'), '03001234567');
    });
    test('convert +92 and 0092 before cutting', () {
      expect(phoneDigits('+92 300 1234567'), '03001234567');
      expect(phoneDigits('+923001234567'), '03001234567');
      expect(phoneDigits('00923001234567'), '03001234567');
      expect(phoneDigits('923001234567'), '03001234567');
      expect(phoneDigits('+92 3'), '03');
    });
    test('messages', () {
      expect(phoneError('0300123'), 'Enter all 11 digits');
      expect(phoneError(''), 'Enter all 11 digits');
      expect(phoneError('', optional: true), isNull);
      expect(phoneError('04001234567'), 'Start with 03, for example 03001234567');
      expect(phoneError('03001234567'), isNull);
      expect(phoneError('+92 300 1234567'), isNull);
    });
  });

  test('km away beyond the limit never looks equal to it', () {
    expect(formatKmAway(5.04, 5), '5.1');
    expect(formatKmAway(5.001, 5), '5.1');
    expect(formatKmAway(5.3, 5), '5.3');
    expect(formatKmAway(7.26, 5), '7.3');
    expect(formatKmAway(2.52, 2.5), '2.52');
  });

  test('same name ignores capitals and spaces', () {
    expect(sameName('Zaiqa', 'zaiqa '), isTrue);
    expect(sameName('Zaiqa', 'ZAI QA'), isTrue);
    expect(sameName('Khan Garments', 'khangarments'), isTrue);
    expect(sameName('Zaiqa', 'Zaiqa 2'), isFalse);
    expect(sameName('', '  '), isFalse);
  });
}
