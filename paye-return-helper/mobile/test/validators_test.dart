import 'package:flutter_test/flutter_test.dart';
import 'package:paye_return_helper/utils/validators.dart';

void main() {
  group('validateKraPin', () {
    test('accepts valid individual and company KRA PINs', () {
      expect(validateKraPin('A123456789B'), isNull);
      expect(validateKraPin('P000999111Z'), isNull);
    });

    test('rejects invalid KRA PIN formats with friendly messages', () {
      expect(validateKraPin(''), isNotNull);
      expect(validateKraPin('A12345'), isNotNull);
      expect(validateKraPin('B123456789C'), contains('A or P'));
      expect(
        validateKraPin('A12345678XB'),
        contains('middle 9 characters'),
      );
      expect(validateKraPin('A123456789b'), contains('capital letter'));
      expect(validateKraPin('a123456789B'), contains('A or P'));
    });
  });

  group('validateGrossSalary', () {
    test('accepts valid amounts and rejects negatives or text', () {
      expect(validateGrossSalary('85000'), isNull);
      expect(validateGrossSalary('85,000.50'), isNull);
      expect(validateGrossSalary('0'), isNull);
      expect(validateGrossSalary('', required: false), isNull);

      expect(validateGrossSalary('', required: true), isNotNull);
      expect(validateGrossSalary('-100'), isNotNull);
      expect(validateGrossSalary('abc'), isNotNull);
    });
  });

  group('formatKes', () {
    test('formats decimal strings with thousands separators', () {
      expect(formatKes('0.00'), 'KES 0.00');
      expect(formatKes('15503.60'), 'KES 15,503.60');
      expect(formatKes('1000000.00'), 'KES 1,000,000.00');
      expect(formatKes(null), 'Not calculated');
    });
  });
}
