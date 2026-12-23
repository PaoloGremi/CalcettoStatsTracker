import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('computeEasterSunday', () {
    test('matches known Easter dates', () {
      expect(computeEasterSunday(2024), DateTime(2024, 3, 31));
      expect(computeEasterSunday(2025), DateTime(2025, 4, 20));
      expect(computeEasterSunday(2026), DateTime(2026, 4, 5));
      expect(computeEasterSunday(2027), DateTime(2027, 3, 28));
      expect(computeEasterSunday(2000), DateTime(2000, 4, 23));
    });
  });

  group('resolveSeasonalTheme', () {
    test('christmas goes from December 1st to January 6th', () {
      expect(
          resolveSeasonalTheme(DateTime(2026, 12, 1)), SeasonalTheme.christmas);
      expect(resolveSeasonalTheme(DateTime(2026, 12, 30)),
          SeasonalTheme.christmas);
      expect(
          resolveSeasonalTheme(DateTime(2027, 1, 2)), SeasonalTheme.christmas);
      expect(resolveSeasonalTheme(DateTime(2027, 1, 6, 23, 59)),
          SeasonalTheme.christmas);
    });

    test('New Year takes December 31st and January 1st from christmas', () {
      expect(resolveSeasonalTheme(DateTime(2026, 12, 31, 23, 59)),
          SeasonalTheme.newYear);
      expect(resolveSeasonalTheme(DateTime(2027, 1, 1)), SeasonalTheme.newYear);
    });

    test('carnival goes from fat Thursday to Shrove Tuesday', () {
      // 2027: Pasqua il 28 marzo. 2024: bisestile, Pasqua il 31 marzo.
      for (final (first, last) in [
        (DateTime(2027, 2, 4), DateTime(2027, 2, 9, 23, 59)),
        (DateTime(2024, 2, 8), DateTime(2024, 2, 13)),
      ]) {
        expect(resolveSeasonalTheme(first), SeasonalTheme.carnival);
        expect(resolveSeasonalTheme(last), SeasonalTheme.carnival);
        expect(
            resolveSeasonalTheme(
                DateTime(first.year, first.month, first.day - 1)),
            SeasonalTheme.none);
        expect(
            resolveSeasonalTheme(DateTime(last.year, last.month, last.day + 1)),
            SeasonalTheme.none);
      }
    });

    test('boundaries around christmas are none', () {
      expect(resolveSeasonalTheme(DateTime(2026, 11, 30)), SeasonalTheme.none);
      expect(resolveSeasonalTheme(DateTime(2027, 1, 7)), SeasonalTheme.none);
    });

    test('October is entirely halloween', () {
      expect(
          resolveSeasonalTheme(DateTime(2026, 10, 1)), SeasonalTheme.halloween);
      expect(resolveSeasonalTheme(DateTime(2026, 10, 31)),
          SeasonalTheme.halloween);
    });

    test('boundaries around October are none', () {
      expect(resolveSeasonalTheme(DateTime(2026, 9, 30)), SeasonalTheme.none);
      expect(resolveSeasonalTheme(DateTime(2026, 11, 1)), SeasonalTheme.none);
    });

    test('June through August is entirely summer', () {
      expect(resolveSeasonalTheme(DateTime(2026, 6, 1)), SeasonalTheme.summer);
      expect(resolveSeasonalTheme(DateTime(2026, 7, 15)), SeasonalTheme.summer);
      expect(resolveSeasonalTheme(DateTime(2026, 8, 31)), SeasonalTheme.summer);
    });

    test('boundaries around summer are none', () {
      expect(resolveSeasonalTheme(DateTime(2026, 5, 31)), SeasonalTheme.none);
      expect(resolveSeasonalTheme(DateTime(2026, 9, 1)), SeasonalTheme.none);
    });

    test('Easter window (2026: Easter Sunday is April 5) is easter', () {
      // Finestra: 7 giorni prima di Pasqua fino a Pasquetta inclusa.
      expect(resolveSeasonalTheme(DateTime(2026, 3, 29)), SeasonalTheme.easter);
      expect(resolveSeasonalTheme(DateTime(2026, 4, 5)), SeasonalTheme.easter);
      expect(resolveSeasonalTheme(DateTime(2026, 4, 6)), SeasonalTheme.easter);
    });

    test('boundaries around the Easter window are none', () {
      expect(resolveSeasonalTheme(DateTime(2026, 3, 28)), SeasonalTheme.none);
      expect(resolveSeasonalTheme(DateTime(2026, 4, 7)), SeasonalTheme.none);
    });

    test('a neutral date outside any window is none', () {
      expect(resolveSeasonalTheme(DateTime(2026, 3, 14)), SeasonalTheme.none);
      expect(resolveSeasonalTheme(DateTime(2026, 5, 15)), SeasonalTheme.none);
    });
  });
}
