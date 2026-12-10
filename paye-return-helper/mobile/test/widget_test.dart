import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paye_return_helper/models/paye_return.dart';
import 'package:paye_return_helper/screens/return_detail_screen.dart';
import 'package:paye_return_helper/screens/return_form_screen.dart';
import 'package:paye_return_helper/screens/returns_list_screen.dart';
import 'package:paye_return_helper/services/api_service.dart';

class FakeApiService extends ApiService {
  List<PayeReturn> itemsToReturn;
  String? errorToThrow;

  FakeApiService({
    this.itemsToReturn = const [],
    this.errorToThrow,
  }) : super(
          baseUrl: 'http://localhost:8000',
          client: MockClient((_) async => http.Response('{}', 200)),
        );

  @override
  Future<List<PayeReturn>> listReturns({String? status, String? search}) async {
    if (errorToThrow != null) {
      throw ApiException(errorToThrow!);
    }
    return itemsToReturn;
  }

  @override
  Future<PayeCalculation> calculatePaye(String grossSalary) async {
    return const PayeCalculation(
      grossSalary: '85000.00',
      nssf: '4320.00',
      shif: '2337.50',
      housingLevy: '1275.00',
      taxablePay: '77067.50',
      taxBeforeRelief: '17903.60',
      personalRelief: '2400.00',
      paye: '15503.60',
    );
  }
}

void main() {
  testWidgets('ReturnFormScreen shows inline KRA PIN error for invalid input',
      (tester) async {
    final api = FakeApiService();
    await tester.pumpWidget(
      MaterialApp(home: ReturnFormScreen(apiService: api)),
    );

    await tester.enterText(find.byKey(const Key('kraPinField')), 'B123456789C');
    await tester.pump();
    const pinError = 'KRA PIN must start with capital A or P.';
    expect(find.text(pinError), findsOneWidget);

    await tester.enterText(find.byKey(const Key('kraPinField')), 'A123456789B');
    await tester.pump();
    expect(find.text(pinError), findsNothing);
  });

  testWidgets('ReturnDetailScreen shows read-only submitted breakdown',
      (tester) async {
    const submitted = PayeReturn(
      id: 1,
      fullName: 'Amina Wanjiku',
      kraPin: 'A123456789B',
      month: '2026-12',
      grossSalary: '85000.00',
      nssf: '4320.00',
      shif: '2337.50',
      housingLevy: '1275.00',
      taxablePay: '77067.50',
      taxBeforeRelief: '17903.60',
      personalRelief: '2400.00',
      paye: '15503.60',
      status: 'SUBMITTED',
      createdAt: '2026-12-10T09:00:00+00:00',
      updatedAt: '2026-12-10T09:05:00+00:00',
      submittedAt: '2026-12-10T09:05:00+00:00',
    );

    await tester.pumpWidget(
      const MaterialApp(home: ReturnDetailScreen(payeReturn: submitted)),
    );

    expect(find.text('Submitted (Read-Only)'), findsOneWidget);
    expect(find.text('Amina Wanjiku'), findsOneWidget);
    expect(find.text('KES 15,503.60'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('ReturnsListScreen displays error state with retry button',
      (tester) async {
    final api = FakeApiService(errorToThrow: 'Could not reach the server.');
    await tester.pumpWidget(
      MaterialApp(home: ReturnsListScreen(apiService: api)),
    );

    await tester.pumpAndSettle();

    expect(find.text('Could not reach the server.'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
  });
}
