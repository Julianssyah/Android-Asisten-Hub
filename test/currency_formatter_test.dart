import 'package:asisten_pribadi/core/utils/currency_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CurrencyFormatter', () {
    test('formats IDR integer amounts with id_ID grouping', () {
      expect(CurrencyFormatter.format(0), 'Rp 0');
      expect(CurrencyFormatter.format(45000), 'Rp 45.000');
      expect(CurrencyFormatter.format(1250000), 'Rp 1.250.000');
      expect(CurrencyFormatter.format(-15000), '-Rp 15.000');
    });

    test('formats signed amounts explicitly', () {
      expect(CurrencyFormatter.formatSigned(5000), '+Rp 5.000');
      expect(CurrencyFormatter.formatSigned(-5000), '-Rp 5.000');
      expect(CurrencyFormatter.formatSigned(0), 'Rp 0');
    });

    test(
      'parses positive user inputs strictly and rejects decimals/negatives',
      () {
        expect(CurrencyFormatter.parsePositiveInput('45000'), 45000);
        expect(CurrencyFormatter.parsePositiveInput('Rp 45.000'), 45000);
        expect(CurrencyFormatter.parsePositiveInput('1.250.000'), 1250000);
        expect(CurrencyFormatter.parsePositiveInput('0'), isNull);
        expect(CurrencyFormatter.parsePositiveInput('-5000'), isNull);
        expect(CurrencyFormatter.parsePositiveInput('12,5'), isNull);
        expect(CurrencyFormatter.parsePositiveInput('12.5'), isNull);
        expect(CurrencyFormatter.parsePositiveInput(''), isNull);
      },
    );

    test('parses signed adjustment inputs while rejecting zero', () {
      expect(CurrencyFormatter.parseNonZeroSignedInput('-12.500'), -12500);
      expect(CurrencyFormatter.parseNonZeroSignedInput('+25000'), 25000);
      expect(CurrencyFormatter.parseNonZeroSignedInput('0'), isNull);
    });

    test(
      'parses BIGINT values from JSON without floating precision issues',
      () {
        expect(CurrencyFormatter.tryParseBigIntFromJson(500000), 500000);
        expect(
          CurrencyFormatter.tryParseBigIntFromJson('9007199254740991'),
          9007199254740991,
        );
        expect(CurrencyFormatter.tryParseBigIntFromJson(12.5), isNull);
      },
    );

    test('parses non-negative inputs including zero and grouped dots', () {
      expect(CurrencyFormatter.parseNonNegativeInput('0'), 0);
      expect(CurrencyFormatter.parseNonNegativeInput('10.000.000'), 10000000);
      expect(CurrencyFormatter.parseNonNegativeInput('-5000'), isNull);
      expect(CurrencyFormatter.parseNonNegativeInput('10,5'), isNull);
    });

    test('formats large amounts compactly for id and en locales', () {
      expect(CurrencyFormatter.formatCompact(450000), 'Rp 450.000');
      expect(CurrencyFormatter.formatCompact(1000000), 'Rp 1 jt');
      expect(CurrencyFormatter.formatCompact(10500000), 'Rp 10,5 jt');
      expect(CurrencyFormatter.formatCompact(1250000), 'Rp 1,25 jt');
      expect(CurrencyFormatter.formatCompact(1500000000), 'Rp 1,5 M');
      expect(CurrencyFormatter.formatCompact(999995000), 'Rp 1 M');
      expect(
        CurrencyFormatter.formatCompact(10500000, localeCode: 'en'),
        'Rp 10.5M',
      );
      expect(CurrencyFormatter.formatSignedCompact(-25000000), '-Rp 25 jt');
      expect(CurrencyFormatter.formatSignedCompact(10000000), '+Rp 10 jt');
    });

    test(
      'ThousandsSeparatorInputFormatter inserts dots and keeps cursor position',
      () {
        final formatter = ThousandsSeparatorInputFormatter();
        final typed = formatter.formatEditUpdate(
          TextEditingValue.empty,
          const TextEditingValue(
            text: '10000000',
            selection: TextSelection.collapsed(offset: 8),
          ),
        );
        expect(typed.text, '10.000.000');
        expect(typed.selection.baseOffset, 10);

        final leadingZero = formatter.formatEditUpdate(
          const TextEditingValue(
            text: '0',
            selection: TextSelection.collapsed(offset: 1),
          ),
          const TextEditingValue(
            text: '0150000',
            selection: TextSelection.collapsed(offset: 7),
          ),
        );
        expect(leadingZero.text, '150.000');
        expect(leadingZero.selection.baseOffset, 7);
      },
    );
  });
}
