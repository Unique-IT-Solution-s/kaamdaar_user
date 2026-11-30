import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../services/auth_api_service.dart';

class KaamdarSubService {
  final String id;
  final String serviceId;
  final String name;
  final String description;
  final String? imageUrl;
  final bool isActive;
  final int sortOrder;

  // Optional fields used by the category listing and detail screens.
  // Defaults preserve compatibility with older constructors/call sites.
  final String tagline;
  final num basePrice;
  final String currency;
  final int estimatedDurationMinutes;
  final String unit;
  final String parentServiceName;

  const KaamdarSubService({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.isActive,
    required this.sortOrder,
    this.tagline = '',
    this.basePrice = 0,
    this.currency = 'INR',
    this.estimatedDurationMinutes = 0,
    this.unit = '',
    this.parentServiceName = '',
  });

  /// API stores base_price in paise (e.g. 49900 = ₹499).
  num get priceInRupees => basePrice / 100;

  factory KaamdarSubService.fromJson(Map<String, dynamic> json) {
    final image = json['image'];
    final rawUrl = image is Map ? image['url'] : null;
    final url = rawUrl?.toString().trim();

    final pricing = json['pricing'];
    final pricingMap = pricing is Map
        ? Map<String, dynamic>.from(pricing)
        : <String, dynamic>{};

    final service = json['service'];
    final serviceMap = service is Map
        ? Map<String, dynamic>.from(service)
        : <String, dynamic>{};

    final rawPrice = pricingMap['base_price'];
    final parsedPrice = rawPrice is num
        ? rawPrice
        : num.tryParse(rawPrice?.toString() ?? '') ?? 0;

    return KaamdarSubService(
      id: json['_id']?.toString() ?? '',
      serviceId: json['service_id']?.toString() ?? '',
      name: json['subservice_name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imageUrl: (url == null || url.isEmpty) ? null : url,
      isActive: json['is_active'] == true,
      sortOrder: int.tryParse('${json['sort_order'] ?? 0}') ?? 0,
      tagline: json['tagline']?.toString() ?? '',
      basePrice: parsedPrice,
      currency: pricingMap['currency']?.toString() ?? 'INR',
      estimatedDurationMinutes:
          int.tryParse('${json['estimated_duration_minutes'] ?? 0}') ?? 0,
      unit: json['unit']?.toString() ?? '',
      parentServiceName: serviceMap['service_name']?.toString() ?? '',
    );
  }
}

/// API client dedicated to sub-services.
/// GET /api/v1/admin/subservices/getAllSubServices?service_id=<serviceId>
class SubServicesApiService {
  SubServicesApiService._();

  static const String _endpoint =
      'http://192.168.1.20:4000/api/v1/admin/subservices/getAllSubServices';
  static const Duration _timeout = Duration(seconds: 60);

  static Future<List<KaamdarSubService>> getAllSubServices(
    String serviceId,
  ) async {
    if (serviceId.trim().isEmpty) {
      throw Exception('Service ID missing hai.');
    }

    final token = await AuthApiService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    try {
      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {'service_id': serviceId.trim()},
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'accesstoken': token,
          'Authorization': 'Bearer $token',
          'x-access-token': token,
        },
      ).timeout(_timeout);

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
          .map((item) => KaamdarSubService.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .where((item) => item.id.isNotEmpty && item.isActive)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      debugPrint('SUB-SERVICES LOADED for $serviceId: ${items.length}');
      return items;
    } on TimeoutException {
      throw Exception('Sub-services API timeout ho gayi.');
    } catch (e) {
      debugPrint('SUB-SERVICES API ERROR: $e');
      rethrow;
    }
  }

  /// Category-wise endpoint for Home -> Category -> Services.
  /// Kept separate so existing service-wise screens remain unchanged.
  static Future<List<KaamdarSubService>> getAllSubServicesByCategory(
    String categoryId,
  ) async {
    final cleanCategoryId = categoryId.trim();
    if (cleanCategoryId.isEmpty) {
      throw Exception('Category ID missing hai.');
    }

    final token = await AuthApiService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    try {
      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {'category_id': cleanCategoryId},
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'accesstoken': token,
          'Authorization': 'Bearer $token',
          'x-access-token': token,
        },
      ).timeout(_timeout);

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

      debugPrint(
        'SUB-SERVICES LOADED for category $cleanCategoryId: ${items.length}',
      );
      return items;
    } on TimeoutException {
      throw Exception('Sub-services API timeout ho gayi.');
    } catch (e) {
      debugPrint('CATEGORY SUB-SERVICES API ERROR: $e');
      rethrow;
    }
  }

}
