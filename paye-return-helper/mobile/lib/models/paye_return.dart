class PayeCalculation {
  final String grossSalary;
  final String nssf;
  final String shif;
  final String housingLevy;
  final String taxablePay;
  final String taxBeforeRelief;
  final String personalRelief;
  final String paye;

  const PayeCalculation({
    required this.grossSalary,
    required this.nssf,
    required this.shif,
    required this.housingLevy,
    required this.taxablePay,
    required this.taxBeforeRelief,
    required this.personalRelief,
    required this.paye,
  });

  factory PayeCalculation.fromJson(Map<String, dynamic> json) {
    return PayeCalculation(
      grossSalary: json['gross_salary'].toString(),
      nssf: json['nssf'].toString(),
      shif: json['shif'].toString(),
      housingLevy: json['housing_levy'].toString(),
      taxablePay: json['taxable_pay'].toString(),
      taxBeforeRelief: json['tax_before_relief'].toString(),
      personalRelief: json['personal_relief'].toString(),
      paye: json['paye'].toString(),
    );
  }
}

class PayeReturn {
  final int id;
  final String fullName;
  final String kraPin;
  final String month;
  final String? grossSalary;
  final String? nssf;
  final String? shif;
  final String? housingLevy;
  final String? taxablePay;
  final String? taxBeforeRelief;
  final String? personalRelief;
  final String? paye;
  final String status;
  final String createdAt;
  final String updatedAt;
  final String? submittedAt;

  const PayeReturn({
    required this.id,
    required this.fullName,
    required this.kraPin,
    required this.month,
    this.grossSalary,
    this.nssf,
    this.shif,
    this.housingLevy,
    this.taxablePay,
    this.taxBeforeRelief,
    this.personalRelief,
    this.paye,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.submittedAt,
  });

  bool get isDraft => status == 'DRAFT';
  bool get isSubmitted => status == 'SUBMITTED';

  PayeCalculation? get calculation {
    if (grossSalary == null ||
        nssf == null ||
        shif == null ||
        housingLevy == null ||
        taxablePay == null ||
        taxBeforeRelief == null ||
        personalRelief == null ||
        paye == null) {
      return null;
    }
    return PayeCalculation(
      grossSalary: grossSalary!,
      nssf: nssf!,
      shif: shif!,
      housingLevy: housingLevy!,
      taxablePay: taxablePay!,
      taxBeforeRelief: taxBeforeRelief!,
      personalRelief: personalRelief!,
      paye: paye!,
    );
  }

  factory PayeReturn.fromJson(Map<String, dynamic> json) {
    String? readOptional(String key) =>
        json[key] == null ? null : json[key].toString();

    return PayeReturn(
      id: json['id'] as int,
      fullName: json['full_name'] as String,
      kraPin: json['kra_pin'] as String,
      month: json['month'] as String,
      grossSalary: readOptional('gross_salary'),
      nssf: readOptional('nssf'),
      shif: readOptional('shif'),
      housingLevy: readOptional('housing_levy'),
      taxablePay: readOptional('taxable_pay'),
      taxBeforeRelief: readOptional('tax_before_relief'),
      personalRelief: readOptional('personal_relief'),
      paye: readOptional('paye'),
      status: json['status'] as String,
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
      submittedAt: readOptional('submitted_at'),
    );
  }
}
