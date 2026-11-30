import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_api_service.dart';

class KaamdarService {
  final String id;
  final String categoryId;
  final String name;
  final String shortDescription;
  final String description;
  final String? imageUrl;
  final num basePrice;
  final String currency;
  final int estimatedDurationMinutes;
  final bool isActive;
  final bool isFeatured;
  final int sortOrder;

  const KaamdarService({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.shortDescription,
    required this.description,
    required this.imageUrl,
    required this.basePrice,
    required this.currency,
    required this.estimatedDurationMinutes,
    required this.isActive,
    required this.isFeatured,
    required this.sortOrder,
  });

  factory KaamdarService.fromJson(Map<String, dynamic> json) {
    final pricing = json['pricing'] is Map
        ? Map<String, dynamic>.from(json['pricing'] as Map)
        : <String, dynamic>{};

    final primaryImage = json['primary_image'];
    final images = json['images'];
    String? imageUrl;

    if (primaryImage is Map) {
      imageUrl = primaryImage['url']?.toString();
    }
    if ((imageUrl == null || imageUrl.trim().isEmpty) && images is List) {
      for (final image in images) {
        if (image is Map) {
          final url = image['url']?.toString();
          if (url != null && url.trim().isNotEmpty) {
            imageUrl = url.trim();
            break;
          }
        }
      }
    }

    return KaamdarService(
      id: json['_id']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      name: json['service_name']?.toString() ?? '',
      shortDescription: json['short_description']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imageUrl: imageUrl,
      // API pricing.base_price is stored in paise (e.g. 69900 = ₹699).
      basePrice: num.tryParse('${pricing['base_price'] ?? 0}') ?? 0,
      currency: pricing['currency']?.toString() ?? 'INR',
      estimatedDurationMinutes:
          int.tryParse('${json['estimated_duration_minutes'] ?? 0}') ?? 0,
      isActive: json['is_active'] == true,
      isFeatured: json['is_featured'] == true,
      sortOrder: int.tryParse('${json['sort_order'] ?? 0}') ?? 0,
    );
  }

  double get priceInRupees => basePrice / 100;
}


class ServicesApiService {
  ServicesApiService._();

  static const String _endpoint =
      'http://192.168.1.20:4000/api/v1/admin/services/getAllServices';
  static const Duration _timeout = Duration(seconds: 200);
  /// Fetch services belonging to one selected category.
  /// GET /getAllServices?category_id=<categoryId>
  static Future<List<KaamdarService>> getServicesByCategory(
    String categoryId,
  ) async {
    if (categoryId.trim().isEmpty) {
      throw Exception('Category ID missing hai.');
    }
    final token = await AuthApiService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }
    try {
      final uri = Uri.parse(_endpoint).replace(
        queryParameters: {'category_id': categoryId.trim()},
      );
      final response = await http.get(uri, headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'accesstoken': token,
        'Authorization': 'Bearer $token',
        'x-access-token': token,
      }).timeout(_timeout);

      final dynamic body;
      try {
        body = jsonDecode(response.body);
      } on FormatException {
        throw Exception('Server se valid services response nahi mila.');
      }
      if (body is! Map) throw Exception('Invalid services response format.');
      final decoded = Map<String, dynamic>.from(body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'HTTP ${response.statusCode}: ${decoded['message'] ?? 'Services fetch failed.'}',
        );
      }
      if (decoded['success'] != true) {
        throw Exception(decoded['message']?.toString() ?? 'Services fetch failed.');
      }
      final data = decoded['data'];
      if (data is! Map || data['services'] is! List) {
        throw Exception('Response mein services list nahi mili.');
      }
      final services = (data['services'] as List)
          .whereType<Map>()
          .map((item) => KaamdarService.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .where((service) => service.id.isNotEmpty && service.isActive)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      debugPrint('SERVICES LOADED for category $categoryId: ${services.length}');
      return services;
    } on TimeoutException {
      throw Exception('Services API timeout ho gayi.');
    } catch (e) {
      debugPrint('SERVICES BY CATEGORY API ERROR: $e');
      rethrow;
    }
  }

  static Future<List<KaamdarService>> getAllServices() async {
    final token = await AuthApiService.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    try {
      final allServices = <KaamdarService>[];
      var page = 1;
      var totalPages = 1;

      do {
        final uri = Uri.parse(_endpoint).replace(
          queryParameters: {'page': '$page', 'limit': '10'},
        );
        debugPrint('FETCHING SERVICES PAGE: $page');

        final response = await http
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'accesstoken': token,
                'Authorization': 'Bearer $token',
                'x-access-token': token,
              },
            )
            .timeout(_timeout);

        final dynamic decodedBody;
        try {
          decodedBody = jsonDecode(response.body);
        } on FormatException {
          throw Exception('Server se valid JSON response nahi mila.');
        }

        if (decodedBody is! Map) {
          throw Exception('Invalid services response format.');
        }
        final decoded = Map<String, dynamic>.from(decodedBody);

        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception(
            'HTTP ${response.statusCode}: ${decoded['message'] ?? 'Services fetch failed.'}',
          );
        }
        if (decoded['success'] != true) {
          throw Exception(decoded['message']?.toString() ?? 'Services fetch failed.');
        }

        final data = decoded['data'];
        if (data is! Map || data['services'] is! List) {
          throw Exception('Response mein services list nahi mili.');
        }

        final pagination = data['pagination'];
        if (pagination is Map) {
          totalPages = int.tryParse('${pagination['total_pages'] ?? 1}') ?? 1;
        }

        final pageServices = (data['services'] as List)
            .whereType<Map>()
            .map((item) => KaamdarService.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .where((service) => service.id.isNotEmpty)
            .toList();
        allServices.addAll(pageServices);
        debugPrint('SERVICES PAGE $page: ${pageServices.length}');
        page++;
      } while (page <= totalPages);

      final unique = <String, KaamdarService>{};
      for (final service in allServices) {
        unique[service.id] = service;
      }
      final result = unique.values.toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      debugPrint('TOTAL SERVICES LOADED: ${result.length}');
      return result;
    } on TimeoutException {
      throw Exception('Services API ne 200 seconds mein response nahi diya.');
    } catch (e) {
      debugPrint('SERVICES API ERROR: $e');
      rethrow;
    }
  }
}
