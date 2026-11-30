
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_api_service.dart';

class KaamdarSubService {
  final String id;
  final String serviceId;
  final String name;
  final String description;
  final String? imageUrl;
  final bool isActive;
  final int sortOrder;

  final int basePrice;
  final String currency;
  final int estimatedDurationMinutes;
  final String unit;
  final String tagline;
  final String parentServiceName;

  const KaamdarSubService({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.isActive,
    required this.sortOrder,
    required this.basePrice,
    required this.currency,
    required this.estimatedDurationMinutes,
    required this.unit,
    required this.tagline,
    required this.parentServiceName,
  });

  double get priceInRupees => basePrice / 100;

  factory KaamdarSubService.fromJson(Map<String, dynamic> json) {
    final image = json['image'];
    final pricing = json['pricing'];
    final service = json['service'];

    final rawUrl = image is Map ? image['url'] : null;
    final imageUrl = rawUrl?.toString().trim();

    return KaamdarSubService(
      id: json['_id']?.toString() ?? '',
      serviceId: json['service_id']?.toString() ?? '',
      name: json['subservice_name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imageUrl: imageUrl == null || imageUrl.isEmpty ? null : imageUrl,
      isActive: json['is_active'] == true,
      sortOrder: int.tryParse('${json['sort_order'] ?? 0}') ?? 0,
      basePrice: int.tryParse(
            '${pricing is Map ? pricing['base_price'] ?? 0 : 0}',
          ) ??
          0,
      currency: pricing is Map
          ? pricing['currency']?.toString() ?? 'INR'
          : 'INR',
      estimatedDurationMinutes:
          int.tryParse('${json['estimated_duration_minutes'] ?? 0}') ?? 0,
      unit: json['unit']?.toString() ?? '',
      tagline: json['tagline']?.toString() ?? '',
      parentServiceName: service is Map
          ? service['service_name']?.toString() ?? ''
          : '',
    );
  }
}

class SubServicesApiService {
  SubServicesApiService._();

  static const String _endpoint =
      'http://192.168.1.20:4000/api/v1/admin/subservices/getAllSubServices';

  static const Duration _timeout = Duration(seconds: 60);

  static Future<Map<String, String>> _headers() async {
    final token = await AuthApiService.getAccessToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'accesstoken': token,
      'Authorization': 'Bearer $token',
      'x-access-token': token,
    };
  }

  static Future<List<KaamdarSubService>> _fetch({
    required String parameter,
    required String id,
  }) async {
    if (id.trim().isEmpty) {
      throw Exception('Service/Category ID missing hai.');
    }

    try {
      final headers = await _headers();

      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {parameter: id.trim()},
      );

      final response = await http
          .get(uri, headers: headers)
          .timeout(_timeout);

      final dynamic body;

      try {
        body = jsonDecode(response.body);
      } on FormatException {
        throw Exception('Server se valid sub-services response nahi mila.');
      }

      if (body is! Map) {
        throw Exception('Invalid sub-services response format.');
      }

      final decoded = Map<String, dynamic>.from(body);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'HTTP ${response.statusCode}: '
          '${decoded['message'] ?? 'Sub-services fetch failed.'}',
        );
      }

      if (decoded['success'] != true) {
        throw Exception(
          decoded['message']?.toString() ?? 'Sub-services fetch failed.',
        );
      }

      final data = decoded['data'];

      if (data is! Map || data['sub_services'] is! List) {
        throw Exception('Response mein sub_services list nahi mili.');
      }

      final items = (data['sub_services'] as List)
          .whereType<Map>()
          .map(
            (item) => KaamdarSubService.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .where((item) => item.id.isNotEmpty && item.isActive)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      debugPrint('SUB-SERVICES LOADED: ${items.length}');

      return items;
    } on TimeoutException {
      throw Exception('Sub-services API timeout ho gayi.');
    } catch (e) {
      debugPrint('SUB-SERVICES API ERROR: $e');
      rethrow;
    }
  }

  // Fetch sub-services using service_id.
  static Future<List<KaamdarSubService>> getAllSubServices(
    String serviceId,
  ) {
    return _fetch(
      parameter: 'service_id',
      id: serviceId,
    );
  }

  // Fetch sub-services using category_id.
  static Future<List<KaamdarSubService>> getAllSubServicesByCategory(
    String categoryId,
  ) {
    return _fetch(
      parameter: 'category_id',
      id: categoryId,
    );
  }
}
