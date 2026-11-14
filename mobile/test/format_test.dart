import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/format.dart';

void main() {
  test('formatRupiah groups thousands with dots', () {
    expect(formatRupiah(0), 'Rp0');
    expect(formatRupiah(500), 'Rp500');
    expect(formatRupiah(3000), 'Rp3.000');
    expect(formatRupiah(10000), 'Rp10.000');
    expect(formatRupiah(92000), 'Rp92.000');
    expect(formatRupiah(1234567), 'Rp1.234.567');
  });

  test('formatDateParam is the YYYY-MM-DD the API expects', () {
    expect(formatDateParam(DateTime(2026, 11, 14)), '2026-11-14');
    expect(formatDateParam(DateTime(2026, 1, 5)), '2026-01-05');
  });

  test('formatDateIndonesian names the weekday and month in Indonesian', () {
    expect(formatDateIndonesian(DateTime(2026, 11, 14)), 'Sabtu, 14 November 2026');
    expect(formatDateIndonesian(DateTime(2026, 1, 5)), 'Senin, 5 Januari 2026');
  });

  test('formatTime is zero-padded 24-hour', () {
    expect(formatTime(DateTime(2026, 11, 14, 13, 42)), '13:42');
    expect(formatTime(DateTime(2026, 11, 14, 9, 5)), '09:05');
  });
}
