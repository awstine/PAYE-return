final RegExp _kraPinPattern = RegExp(r'^[AP][0-9]{9}[A-Z]$');
final RegExp _decimalPattern = RegExp(r'^\d+(\.\d{1,2})?$');

const List<String> monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String? validateFullName(String? value) {
  final cleaned = (value ?? '').trim();
  if (cleaned.isEmpty) {
    return 'Enter the taxpayer full name.';
  }
  if (cleaned.length < 2) {
    return 'Full name must be at least 2 characters.';
  }
  return null;
}

String? validateKraPin(String? value) {
  final cleaned = (value ?? '').trim();
  if (cleaned.isEmpty) {
    return 'Enter the KRA PIN.';
  }
  if (cleaned.length != 11) {
    return 'KRA PIN must be 11 characters (e.g. A123456789B).';
  }
  if (cleaned[0] != 'A' && cleaned[0] != 'P') {
    return 'KRA PIN must start with capital A or P.';
  }
  final middle = cleaned.substring(1, 10);
  if (!RegExp(r'^[0-9]{9}$').hasMatch(middle)) {
    return 'The middle 9 characters must all be digits.';
  }
  if (!RegExp(r'^[A-Z]$').hasMatch(cleaned[10])) {
    return 'KRA PIN must end with a capital letter (A-Z).';
  }
  if (!_kraPinPattern.hasMatch(cleaned)) {
    return 'Enter a valid KRA PIN (e.g. A123456789B).';
  }
  return null;
}

String cleanSalaryInput(String value) {
  return value.replaceAll(',', '').trim();
}

String? validateGrossSalary(String? value, {bool required = true}) {
  final cleaned = cleanSalaryInput(value ?? '');
  if (cleaned.isEmpty) {
    return required ? 'Enter the monthly gross salary.' : null;
  }
  if (cleaned.startsWith('-')) {
    return 'Gross salary cannot be negative.';
  }
  if (!_decimalPattern.hasMatch(cleaned)) {
    return 'Enter a valid amount (up to 2 decimal places).';
  }
  return null;
}

String formatKes(String? rawAmount) {
  if (rawAmount == null || rawAmount.trim().isEmpty) {
    return 'Not calculated';
  }

  final cleaned = rawAmount.trim();
  final parts = cleaned.split('.');
  final whole = parts[0];
  final fraction = parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';

  final buffer = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    final reverseIndex = whole.length - i;
    buffer.write(whole[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(',');
    }
  }
  return 'KES ${buffer.toString()}.$fraction';
}

String formatMonthLabel(String yyyyMm) {
  final parts = yyyyMm.split('-');
  if (parts.length != 2) {
    return yyyyMm;
  }
  final year = parts[0];
  final monthNum = int.tryParse(parts[1]);
  if (monthNum == null || monthNum < 1 || monthNum > 12) {
    return yyyyMm;
  }
  return '${monthNames[monthNum - 1]} $year';
}
