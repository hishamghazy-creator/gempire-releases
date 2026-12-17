/// A decimal from a server response. This type provides display formatting
/// only; it has no addition/subtraction operators or null-to-zero fallback.
class ServerAmount {
  const ServerAmount._(this._negative, this._units, this._fraction);

  final bool _negative;
  final String _units;
  final String _fraction;

  static final _decimal = RegExp(r'^(-?)(\d+)(?:\.(\d+))?(?:[eE]([+-]?\d+))?$');

  /// The service may serialize a decimal as JSON text or as a JSON number.
  /// Work over its decimal spelling and never convert text to binary double.
  /// Missing and malformed amounts are unavailable, not zero.
  static ServerAmount? read(Object? value) {
    if (value is! String && value is! num) return null;
    final raw = value.toString();
    if (raw.length > 128) return null;
    final match = _decimal.firstMatch(raw);
    if (match == null || match.end != raw.length) return null;
    final preceding = match[2]!;
    final exponent = int.tryParse(match[4] ?? '0');
    if (exponent == null || exponent.abs() > 128) return null;
    final digits = '$preceding${match[3] ?? ''}';
    final point = preceding.length + exponent;
    final String units;
    final String fraction;
    if (point <= 0) {
      units = '0';
      fraction = '${'0' * -point}$digits';
    } else if (point >= digits.length) {
      units = '$digits${'0' * (point - digits.length)}';
      fraction = '';
    } else {
      units = digits.substring(0, point);
      fraction = digits.substring(point);
    }
    return ServerAmount._(
      match[1] == '-',
      BigInt.parse(units).toString(),
      fraction,
    );
  }

  bool get isZero => _units == '0' && !_fraction.contains(RegExp(r'[1-9]'));

  /// Web finance's fixed two-decimal display with Latin digits. Rounding
  /// affects display only; the server remains authoritative for the amount.
  String displayTwoDecimals() {
    final padded = _fraction.padRight(3, '0');
    var units = _units;
    var cents = int.parse(padded.substring(0, 2));
    if (padded.codeUnitAt(2) >= 53) {
      cents++;
      if (cents == 100) {
        units = (BigInt.parse(units) + BigInt.one).toString();
        cents = 0;
      }
    }
    final sign = _negative && (units != '0' || cents != 0) ? '-' : '';
    final grouped = units.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$sign$grouped.${cents.toString().padLeft(2, '0')}';
  }
}
