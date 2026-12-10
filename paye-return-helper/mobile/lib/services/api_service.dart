import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/paye_return.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });

  @override
  String toString() => message;
}

class ApiService {
  final String baseUrl;
  final http.Client _client;

  ApiService({
    String? baseUrl,
    http.Client? client,
  })  : baseUrl = (baseUrl ?? apiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  static const Duration _timeout = Duration(seconds: 10);
  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Future<PayeCalculation> calculatePaye(String grossSalary) async {
    final data = await _sendRequest(
      () => _client.post(
        Uri.parse('$baseUrl/calculate'),
        headers: _jsonHeaders,
        body: jsonEncode({'gross_salary': grossSalary}),
      ),
    );
    return PayeCalculation.fromJson(data);
  }

  Future<List<PayeReturn>> listReturns({
    String? status,
    String? search,
  }) async {
    final queryParams = <String, String>{};
    if (status != null && status.isNotEmpty) {
      queryParams['status'] = status;
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final uri = Uri.parse('$baseUrl/returns').replace(
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );
    final data = await _sendRequest(
      () => _client.get(uri, headers: _jsonHeaders),
    );
    final items = (data['items'] as List<dynamic>? ?? []);
    return items
        .map((item) => PayeReturn.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<PayeReturn> getReturn(int id) async {
    final data = await _sendRequest(
      () => _client.get(
        Uri.parse('$baseUrl/returns/$id'),
        headers: _jsonHeaders,
      ),
    );
    return PayeReturn.fromJson(data);
  }

  Future<PayeReturn> createReturn({
    required String fullName,
    required String kraPin,
    required String month,
    String? grossSalary,
  }) async {
    final data = await _sendRequest(
      () => _client.post(
        Uri.parse('$baseUrl/returns'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'full_name': fullName.trim(),
          'kra_pin': kraPin.trim(),
          'month': month.trim(),
          'gross_salary':
              (grossSalary != null && grossSalary.trim().isNotEmpty)
                  ? grossSalary.trim()
                  : null,
        }),
      ),
    );
    return PayeReturn.fromJson(data);
  }

  Future<PayeReturn> updateReturn(
    int id, {
    required String fullName,
    required String kraPin,
    required String month,
    String? grossSalary,
  }) async {
    final data = await _sendRequest(
      () => _client.put(
        Uri.parse('$baseUrl/returns/$id'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'full_name': fullName.trim(),
          'kra_pin': kraPin.trim(),
          'month': month.trim(),
          'gross_salary':
              (grossSalary != null && grossSalary.trim().isNotEmpty)
                  ? grossSalary.trim()
                  : null,
        }),
      ),
    );
    return PayeReturn.fromJson(data);
  }

  Future<PayeReturn> submitReturn(int id) async {
    final data = await _sendRequest(
      () => _client.post(
        Uri.parse('$baseUrl/returns/$id/submit'),
        headers: _jsonHeaders,
      ),
    );
    return PayeReturn.fromJson(data);
  }

  Future<void> deleteReturn(int id) async {
    await _sendRequest(
      () => _client.delete(
        Uri.parse('$baseUrl/returns/$id'),
        headers: _jsonHeaders,
      ),
    );
  }

  Future<Map<String, dynamic>> _sendRequest(
    Future<http.Response> Function() request,
  ) async {
    http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. Check that the backend API is running.',
      );
    } on SocketException {
      throw const ApiException(
        'Could not reach the server. Check your connection and backend API URL.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Could not reach the server. Check that the backend API is running.',
      );
    }

    Map<String, dynamic> decoded = {};
    if (response.body.isNotEmpty) {
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
        }
      } catch (_) {
        throw ApiException(
          'Server returned an unexpected response (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final errorObj = decoded['error'];
    if (errorObj is Map<String, dynamic>) {
      final message = errorObj['message']?.toString() ?? 'Request failed.';
      final rawDetails = errorObj['details'];
      final fieldErrors = <String, String>{};
      if (rawDetails is Map<String, dynamic>) {
        rawDetails.forEach((key, value) {
          fieldErrors[key] = value.toString();
        });
      }
      throw ApiException(
        message,
        statusCode: response.statusCode,
        fieldErrors: fieldErrors,
      );
    }

    throw ApiException(
      'Request failed with status ${response.statusCode}.',
      statusCode: response.statusCode,
    );
  }
}
