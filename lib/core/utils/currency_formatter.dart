import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Strict integer-only IDR formatter and parser.
///
/// Money amounts are always `int` (`BIGINT` full Rupiah units in PostgreSQL).
/// Never use `double` for monetary calculations.
abstract final class CurrencyFormatter {
  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _groupingFormat = NumberFormat.decimalPattern(
    'id_ID',
  );

  /// Formats an integer Rupiah amount, e.g. `45000` -> `Rp 45.000`, `-5000` -> `-Rp 5.000`.
  static String format(int amount) {
    if (amount < 0) {
      return '-${_idrFormat.format(-amount)}';
    }
    return _idrFormat.format(amount);
  }

  /// Formats a signed integer amount with explicit `+` for positive values.
  static String formatSigned(int amount) {
    if (amount > 0) return '+${_idrFormat.format(amount)}';
    if (amount < 0) return '-${_idrFormat.format(-amount)}';
    return _idrFormat.format(0);
  }

  /// Formats an integer Rupiah amount either in full or compact (`>= 1 jt`) form.
  static String formatDisplay(
    int amount, {
    bool compact = false,
    String localeCode = 'id',
  }) {
    if (!compact) return format(amount);
    return formatCompact(amount, localeCode: localeCode);
  }

  /// Formats a signed integer Rupiah amount either in full or compact form.
  static String formatSignedDisplay(
    int amount, {
    bool compact = false,
    String localeCode = 'id',
  }) {
    if (!compact) return formatSigned(amount);
    return formatSignedCompact(amount, localeCode: localeCode);
  }

  /// Formats amounts `>= 1.000.000` compactly (`Rp 10 jt`, `Rp 1,5 M` / `Rp 10M`, `Rp 1.5B`)
  /// using integer arithmetic without floating-point rounding drift.
  static String formatCompact(int amount, {String localeCode = 'id'}) {
    final isNeg = amount < 0;
    final abs = amount.abs();
    if (abs < 1000000) {
      return format(amount);
    }

    final isId = localeCode != 'en';
    final decimalSep = isId ? ',' : '.';
    final tiers = <({int divisor, String suffix})>[
      (divisor: 1000000, suffix: isId ? ' jt' : 'M'),
      (divisor: 1000000000, suffix: isId ? ' M' : 'B'),
      (divisor: 1000000000000, suffix: ' T'),
    ];

    var tierIndex = 0;
    if (abs >= 1000000000000) {
      tierIndex = 2;
    } else if (abs >= 1000000000) {
      tierIndex = 1;
    }

    var scaled =
        (abs * 100 + tiers[tierIndex].divisor ~/ 2) ~/ tiers[tierIndex].divisor;
    if (scaled >= 100000 && tierIndex < tiers.length - 1) {
      tierIndex += 1;
      scaled =
          (abs * 100 + tiers[tierIndex].divisor ~/ 2) ~/
          tiers[tierIndex].divisor;
    }

    final whole = scaled ~/ 100;
    final frac = scaled % 100;
    final String numberPart;
    if (frac == 0) {
      numberPart = formatNumberOnly(whole);
    } else if (frac % 10 == 0) {
      numberPart = '${formatNumberOnly(whole)}$decimalSep${frac ~/ 10}';
    } else {
      numberPart =
          '${formatNumberOnly(whole)}$decimalSep${frac.toString().padLeft(2, '0')}';
    }

    final core = 'Rp $numberPart${tiers[tierIndex].suffix}';
    return isNeg ? '-$core' : core;
  }

  /// Compact signed Rupiah formatting (`+Rp 10 jt`, `-Rp 2,5 M`).
  static String formatSignedCompact(int amount, {String localeCode = 'id'}) {
    if (amount > 0) return '+${formatCompact(amount, localeCode: localeCode)}';
    if (amount < 0) return formatCompact(amount, localeCode: localeCode);
    return format(0);
  }

  /// Formats numeric grouping without currency symbol, e.g. `45000` -> `45.000`.
  static String formatNumberOnly(int amount) {
    return _groupingFormat.format(amount);
  }

  /// Formats a digit string with Indonesian thousand-dot separators safely
  /// without integer bit-width overflow on arbitrary lengths.
  static String formatDigitString(String rawDigits) {
    final digitsOnly = rawDigits.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return '';
    final normalized = digitsOnly.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final buffer = StringBuffer();
    for (var i = 0; i < normalized.length; i++) {
      final fromRight = normalized.length - i;
      if (i > 0 && fromRight % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(normalized[i]);
    }
    return buffer.toString();
  }

  /// Parses JSON `BIGINT` values safely into `int` without going through `double`.
  static int? tryParseBigIntFromJson(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      return int.tryParse(trimmed);
    }
    if (raw is num) {
      if (raw.isNaN || raw.isInfinite) return null;
      if (raw % 1 != 0) return null;
      return raw.toInt();
    }
    return null;
  }

  /// Parses user Rupiah input (e.g. `Rp 45.000` or `45000`) into a strict positive integer.
  /// Rejects empty values, decimals (`,` or fractional `.`), zero, and negatives.
  static int? parsePositiveInput(String raw) {
    final parsed = _parseUserInputInternal(raw, allowNegative: false);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  /// Parses user non-negative Rupiah input (allows `0`, rejects negatives/decimals).
  static int? parseNonNegativeInput(String raw) {
    final parsed = _parseUserInputInternal(raw, allowNegative: false);
    if (parsed == null || parsed < 0) return null;
    return parsed;
  }

  /// Parses user input for `adjustment` (allows negative or positive, rejects 0 and decimals).
  static int? parseNonZeroSignedInput(String raw) {
    final parsed = _parseUserInputInternal(raw, allowNegative: true);
    if (parsed == null || parsed == 0) return null;
    return parsed;
  }

  static int? _parseUserInputInternal(
    String raw, {
    required bool allowNegative,
  }) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    var isNegative = false;
    if (cleaned.startsWith('-')) {
      if (!allowNegative) return null;
      isNegative = true;
      cleaned = cleaned.substring(1).trim();
    } else if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1).trim();
    }

    cleaned = cleaned.replaceAll(RegExp(r'^rp\s*', caseSensitive: false), '');
    // Reject comma decimals or trailing fractional parts.
    if (cleaned.contains(',')) return null;

    // Allow Indonesian thousand dots like "45.000" only if groups match 3 digits or no dots.
    if (cleaned.contains('.')) {
      final validGrouped = RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(cleaned);
      if (!validGrouped) return null;
      cleaned = cleaned.replaceAll('.', '');
    }

    cleaned = cleaned.replaceAll(' ', '');
    if (!RegExp(r'^\d+$').hasMatch(cleaned)) return null;

    final value = int.tryParse(cleaned);
    if (value == null) return null;
    return isNegative ? -value : value;
  }
}

/// Formats digit input with live Indonesian thousand-dot separators (`10000000` -> `10.000.000`)
/// while preserving cursor distance from the right edge of the digits.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) {
      return TextEditingValue.empty;
    }

    final selectionEnd = newValue.selection.end.clamp(0, raw.length);
    var digitsBeforeCursor = 0;
    for (var i = 0; i < selectionEnd; i++) {
      final unit = raw.codeUnitAt(i);
      if (unit >= 48 && unit <= 57) {
        digitsBeforeCursor += 1;
      }
    }

    final formatted = CurrencyFormatter.formatDigitString(digitsOnly);
    final digitsAfterNormalized = digitsOnly.replaceFirst(
      RegExp(r'^0+(?=\d)'),
      '',
    );
    final trimmedLeadingZeros =
        digitsOnly.length - digitsAfterNormalized.length;
    final effectiveDigitsBefore = (digitsBeforeCursor - trimmedLeadingZeros)
        .clamp(0, digitsAfterNormalized.length);

    var cursorOffset = 0;
    var countedDigits = 0;
    while (cursorOffset < formatted.length &&
        countedDigits < effectiveDigitsBefore) {
      final unit = formatted.codeUnitAt(cursorOffset);
      if (unit >= 48 && unit <= 57) {
        countedDigits += 1;
      }
      cursorOffset += 1;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }
}
