// Pure Dart — zero Flutter UI imports.
// Decimal-safe pure-integer helpers matching drid_reference.py bit-for-bit.

abstract final class DecimalMath {
  /// Multiply decimal number [value] by 10^[scaleDigits] and round half up to int.
  static int roundHalfUpScaled(Object value, [int scaleDigits = 0]) {
    if (value is int) {
      var mult = 1;
      for (var i = 0; i < scaleDigits; i++) {
        mult *= 10;
      }
      return value * mult;
    }

    var str = value.toString().trim();
    var negative = false;
    if (str.startsWith('-')) {
      negative = true;
      str = str.substring(1);
    } else if (str.startsWith('+')) {
      str = str.substring(1);
    }

    if (str.contains('e') || str.contains('E')) {
      str = double.parse(str).toStringAsFixed(12).replaceFirst(RegExp(r'\.?0+$'), '');
    }

    final dotIdx = str.indexOf('.');
    var intPart = dotIdx == -1 ? str : str.substring(0, dotIdx);
    final fracPart = dotIdx == -1 ? '' : str.substring(dotIdx + 1);
    intPart = intPart.replaceFirst(RegExp(r'^0+'), '');
    if (intPart.isEmpty) intPart = '0';

    final paddedFrac = fracPart.padRight(scaleDigits + 1, '0');
    final shifted = intPart + paddedFrac.substring(0, scaleDigits);
    final nextDigit = int.parse(paddedFrac[scaleDigits]);

    var result = int.parse(shifted);
    if (nextDigit >= 5) {
      result += 1;
    }
    return negative ? -result : result;
  }

  static int bmiTenths(Object weightKg, int heightCm) {
    final wt10 = roundHalfUpScaled(weightKg, 1);
    final h2 = heightCm * heightCm;
    return (2 * wt10 * 10000 + h2) ~/ (2 * h2);
  }

  static int hba1cTenths(Object pct) => roundHalfUpScaled(pct, 1);

  static int weightedScore(int weightedTenthsSum, int totalWeight) {
    return (20 * weightedTenthsSum + totalWeight) ~/ (2 * totalWeight);
  }
}
