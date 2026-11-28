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
  final num basePrice;
  final String currency;
  final int estimatedDurationMinutes;
  final String unit;
  final String tagline;
  final String parentServiceName;

  double get priceInRupees => basePrice / 100;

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

  factory KaamdarSubService.fromJson(Map<String, dynamic> json) {
    final image = json['image'];
    final rawUrl = image is Map ? image['url'] : null;
    final url = rawUrl?.toString().trim();
    final pricing = json['pricing'] is Map
        ? Map<String, dynamic>.from(json['pricing'] as Map)
        : <String, dynamic>{};
    final service = json['service'];

    return KaamdarSubService(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      serviceId: (json['service_id'] ?? '').toString(),
      name: (json['subservice_name'] ?? json['name'] ?? '').toString(),
      description: json['description']?.toString() ?? '',
      imageUrl: (url == null || url.isEmpty) ? null : url,
      isActive: json['is_active'] == true,
      sortOrder: int.tryParse('${json['sort_order'] ?? 0}') ?? 0,
      // Backend base_price is stored in paise (49900 = ₹499).
      basePrice: num.tryParse('${pricing['base_price'] ?? 0}') ?? 0,
      currency: pricing['currency']?.toString() ?? 'INR',
      estimatedDurationMinutes:
          int.tryParse('${json['estimated_duration_minutes'] ?? 0}') ?? 0,
      unit: json['unit']?.toString() ?? '',
      tagline: json['tagline']?.toString() ?? '',
      parentServiceName:
          service is Map ? (service['service_name']?.toString() ?? '') : '',
    );
  }
}

/// API client dedicated to sub-services.
/// Category: GET /getAllSubServices?category_id=<categoryId>
/// Service:  GET /getAllSubServices?service_id=<serviceId>
class SubServicesApiService {
  SubServicesApiService._();

  static const String _endpoint =
      'http://192.168.1.7:4000/api/v1/admin/subservices/getAllSubServices';
  static const Duration _timeout = Duration(seconds: 60);

  static Future<String> _getToken() async {
    final token = await AuthApiService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }
    return token.trim();
  }

  static Map<String, String> _headers(String token) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'accesstoken': token,
        'Authorization': 'Bearer $token',
        'x-access-token': token,
      };

  static Future<List<KaamdarSubService>> _fetch({
    required String parameter,
    required String id,
  }) async {
    if (id.trim().isEmpty) {
      throw Exception('$parameter missing hai.');
    }

    final token = await _getToken();

    try {
      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {parameter: id.trim()},
      );

      debugPrint('FETCHING SUB-SERVICES: $uri');

      final response = await http
          .get(uri, headers: _headers(token))
          .timeout(_timeout);

      debugPrint('SUB-SERVICES HTTP STATUS: ${response.statusCode}');

      dynamic body;
      try {
        body = jsonDecode(response.body);
      } on FormatException {
        throw Exception('Server se valid sub-services response nahi mila.');
      }

      if (body is! Map) {
        throw Exception('Invalid sub-services response format.');
      }

      final decoded = Map<String, dynamic>.from(body);
      debugPrint('FULL SUB-SERVICES RESPONSE: ${response.body}');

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

      final rawItems = data['sub_services'] as List;
      debugPrint('RAW SUB-SERVICES RECEIVED: ${rawItems.length}');

      final items = <KaamdarSubService>[];
      for (final raw in rawItems) {
        if (raw is! Map) {
          debugPrint('SKIPPED: sub-service item is not a JSON object.');
          continue;
        }

        final item = KaamdarSubService.fromJson(
          Map<String, dynamic>.from(raw),
        );

        debugPrint(
          'SUB-SERVICE: ${item.name} | ID: ${item.id} | '
          'ACTIVE: ${item.isActive}',
        );

        // Intentionally do NOT filter by isActive here.
        // The customer requested all records returned by this API.
        if (item.id.isNotEmpty) {
          items.add(item);
        } else {
          debugPrint('SKIPPED SUB-SERVICE: ID is empty (${item.name})');
        }
      }

      items.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      debugPrint(
        'TOTAL SUB-SERVICES DISPLAY-ELIGIBLE for $id: ${items.length}',
      );
      return items;
    } on TimeoutException {
      throw Exception('Sub-services API timeout ho gayi.');
    } catch (e) {
      debugPrint('SUB-SERVICES API ERROR: $e');
      rethrow;
    }
  }

  /// Fetch all sub-services belonging to a category.
  static Future<List<KaamdarSubService>> getAllSubServicesByCategory(
    String categoryId,
  ) {
    return _fetch(parameter: 'category_id', id: categoryId);
  }

  /// Fetch all sub-services belonging to a service.
  static Future<List<KaamdarSubService>> getAllSubServices(
    String serviceId,
  ) {
    return _fetch(parameter: 'service_id', id: serviceId);
  }
}
