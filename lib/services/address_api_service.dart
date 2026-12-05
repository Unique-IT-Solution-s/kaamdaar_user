import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_api_service.dart';

class CustomerAddress {
  final String id;
  final String label;
  final String city;
  final String line1;
  final String line2;
  final String landmark;
  final String postalCode;
  final String postOffice;
  final bool isDefault;

  const CustomerAddress({
    required this.id,
    required this.label,
    required this.city,
    required this.line1,
    required this.line2,
    required this.landmark,
    required this.postalCode,
    required this.postOffice,
    this.isDefault = false,
  });

  factory CustomerAddress.fromJson(Map value) {
    final cityValue = value['city_id'];
    return CustomerAddress(
      id: (value['_id'] ?? '').toString(),
      label: (value['label'] ?? 'OTHER').toString(),
      city: cityValue is Map
          ? (cityValue['city_name'] ?? '').toString()
          : (value['city'] ?? '').toString(),
      line1: (value['address_line1'] ?? '').toString(),
      line2: (value['address_line2'] ?? '').toString(),
      landmark: (value['landmark'] ?? '').toString(),
      postalCode: (value['postal_code'] ?? '').toString(),
      postOffice: (value['post_office'] ?? '').toString(),
      isDefault: value['is_default'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    '_id': id,
    'label': label,
    'city': city,
    'address_line1': line1,
    'address_line2': line2,
    'landmark': landmark,
    'postal_code': postalCode,
    'post_office': postOffice,
    'is_default': isDefault,
  };
}

class PincodeLocation {
  final String postalCode;
  final String city;
  final List<String> postOffices;

  const PincodeLocation({
    required this.postalCode,
    required this.city,
    required this.postOffices,
  });

  factory PincodeLocation.fromJson(Map value) {
    final cityValue = value['city'];
    final officesValue = value['post_offices'];
    final offices = officesValue is List
        ? officesValue
            .whereType<Map>()
            .map((e) => (e['name'] ?? '').toString())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList()
        : <String>[];

    return PincodeLocation(
      postalCode: (value['postal_code'] ?? '').toString(),
      city: cityValue is Map
          ? (cityValue['city_name'] ?? '').toString()
          : '',
      postOffices: offices,
    );
  }
}

class AddressApiService {
  static const String _base =
      'http://192.168.1.20:4000/api/v1';

  static Future<Map<String, String>> _headers() async {
    final token = await AuthApiService.getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Login session missing. Please login again.');
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'accessToken': token,
      'Authorization': 'Bearer $token',
      'x-access-token': token,
    };
  }

  static Future<Map<String, dynamic>> _send(
    Future<http.Response> Function(Map<String, String>) request,
  ) async {
    final response = await request(await _headers())
        .timeout(const Duration(seconds: 30));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception('Invalid server response.');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded is! Map ||
        !(decoded['success'] == true || decoded['status'] == true)) {
      throw Exception(
        decoded is Map
            ? (decoded['message'] ?? 'Request failed').toString()
            : 'Request failed',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  static dynamic _dataAddress(Map<String, dynamic> result) {
    final data = result['data'];
    if (data is Map && data['address'] is Map) {
      return data['address'];
    }
    return data;
  }

  static Future<PincodeLocation> getPincodeLocation(
    String pincode,
  ) async {
    final pin = pincode.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      throw Exception('Enter a valid 6-digit PIN code.');
    }

    final result = await _send(
      (headers) => http.get(
        Uri.parse('$_base/location/pincode/$pin'),
        headers: headers,
      ),
    );

    final data = result['data'];
    if (data is! Map) {
      throw Exception('Location data not found.');
    }
    return PincodeLocation.fromJson(data);
  }

  static Future<List<CustomerAddress>> getCustomerAddresses() async {
    final result = await _send(
      (headers) => http.get(
        Uri.parse('$_base/customer/getCustomerAddresses'),
        headers: headers,
      ),
    );

    final data = result['data'];
    final raw = data is Map ? data['addresses'] : data;
    if (raw is! List) return [];

    return raw
        .whereType<Map>()
        .map(CustomerAddress.fromJson)
        .toList();
  }

  static Future<CustomerAddress> addAddress({
    required String label,
    required String addressLine1,
    required String addressLine2,
    required String landmark,
    required String postalCode,
    required String postOffice,
  }) async {
    final body = {
      'label': label,
      'address_line1': addressLine1,
      'address_line2': addressLine2,
      'landmark': landmark,
      'postal_code': postalCode,
      'post_office': postOffice,
      'latitude': null,
      'longitude': null,
    };

    final result = await _send(
      (headers) => http.post(
        Uri.parse('$_base/customer/addresses'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );

    final raw = _dataAddress(result);
    if (raw is! Map || raw['_id'] == null) {
      throw Exception('Saved address details were not returned by server.');
    }
    return CustomerAddress.fromJson(raw);
  }

  static Future<CustomerAddress> updateAddress({
    required String addressId,
    required String label,
    required String addressLine1,
    required String addressLine2,
    required String landmark,
    required String postalCode,
    required String postOffice,
  }) async {
    final body = {
      'label': label,
      'address_line1': addressLine1,
      'address_line2': addressLine2,
      'landmark': landmark,
      'postal_code': postalCode,
      'post_office': postOffice,
    };

    final result = await _send(
      (headers) => http.patch(
        Uri.parse('$_base/customer/addresses/$addressId'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );

    final raw = _dataAddress(result);
    if (raw is! Map || raw['_id'] == null) {
      throw Exception('Updated address details were not returned by server.');
    }
    return CustomerAddress.fromJson(raw);
  }

  // Confirm these two routes with backend developer.
  static Future<void> deleteAddress(String addressId) async {
    await _send(
      (headers) => http.delete(
        Uri.parse('$_base/customer/addresses/$addressId'),
        headers: headers,
      ),
    );
  }

  static Future<void> setDefaultAddress(String addressId) async {
    await _send(
      (headers) => http.patch(
        Uri.parse('$_base/customer/addresses/$addressId/default'),
        headers: headers,
        body: jsonEncode({}),
      ),
    );
  }
}
