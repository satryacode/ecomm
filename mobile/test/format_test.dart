import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/format.dart';
import 'package:kantin_pos/models/transaction.dart';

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

  test('formatTransactionTitle is # plus a four-digit id, then the local time',
      () {
    // The fixture is what the app really gets, not a hand-built local time:
    // the server sends "+07:00" and Transaction.fromJson runs it through
    // DateTime.parse, which normalises any non-Z offset to UTC. A local
    // DateTime here would make the .toLocal() in formatTransactionTitle an
    // identity, and the test would still pass with that call deleted.
    final paidAt = DateTime.parse('2026-11-14T13:42:00+07:00');
    expect(paidAt.isUtc, isTrue);

    final tx = Transaction(
      id: 37,
      status: 'paid',
      total: 72000,
      paidAt: paidAt,
      items: const [],
    );

    // The expected time comes from the same conversion the code does, so the
    // test is honest on a machine in any timezone instead of hardcoding the
    // "13:42" only a Jakarta machine would print.
    expect(formatTransactionTitle(tx), '#0037  ${formatTime(paidAt.toLocal())}');

    // ...and it must NOT be the UTC reading, which is what dropping
    // .toLocal() would print: 7 hours early for a Jakarta cashier, on the one
    // screen whose whole purpose is showing the right day and time. On a
    // machine actually running in UTC there is nothing to tell apart, so say
    // so rather than let the assertion quietly become a tautology.
    if (paidAt.toLocal().hour != paidAt.hour) {
      expect(formatTransactionTitle(tx), isNot('#0037  ${formatTime(paidAt)}'));
    }
  });
}
