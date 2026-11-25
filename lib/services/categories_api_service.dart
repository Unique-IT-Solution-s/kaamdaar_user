
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_api_service.dart';
import '../widgets/home_category_section.dart';

class CategoriesApiService {
  CategoriesApiService._();

  static const String _endpoint =
      'http://192.168.1.7:4000/api/v1/admin/categories?is_active=true';

  static const Duration _timeout = Duration(seconds: 200);

  static Future<List<KaamdarCategory>> getAllCategories() async {
    final token = await AuthApiService.getAccessToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    try {
      final List<KaamdarCategory> allCategories = [];

      int currentPage = 1;
      int totalPages = 1;

      do {
        final uri = Uri.parse(_endpoint).replace(
          queryParameters: {
            'page': currentPage.toString(),
            'limit': '10',
          },
        );

        debugPrint('FETCHING CATEGORY PAGE: $currentPage');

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

        debugPrint('STATUS: ${response.statusCode}');

        final dynamic body;

        try {
          body = jsonDecode(response.body);
        } on FormatException {
          throw Exception('Server se valid JSON response nahi mila.');
        }

        if (body is! Map) {
          throw Exception('Invalid categories response format.');
        }

        final decoded = Map<String, dynamic>.from(body);

        if (response.statusCode < 200 ||
            response.statusCode >= 300) {
          throw Exception(
            'HTTP ${response.statusCode}: '
            '${decoded['message'] ?? 'Categories fetch failed.'}',
          );
        }

        if (decoded['success'] != true) {
          throw Exception(
            decoded['message']?.toString() ??
                'Categories fetch failed.',
          );
        }

        final data = decoded['data'];

        if (data is! Map) {
          throw Exception('Invalid categories data.');
        }

        final rawCategories = data['categories'];

        if (rawCategories is! List) {
          throw Exception('Response mein categories list nahi mili.');
        }

        final pagination = data['pagination'];

        if (pagination is Map) {
          totalPages = int.tryParse(
                '${pagination['total_pages'] ?? 1}',
              ) ??
              1;
        }

        final pageCategories = rawCategories
            .whereType<Map>()
            .map(
              (item) => KaamdarCategory.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .where((category) => category.id.isNotEmpty)
            .toList();

        allCategories.addAll(pageCategories);

        debugPrint(
          'PAGE $currentPage LOADED: ${pageCategories.length}',
        );

        currentPage++;
      } while (currentPage <= totalPages);

      // Remove duplicate categories if any.
      final uniqueCategories = <String, KaamdarCategory>{};

      for (final category in allCategories) {
        uniqueCategories[category.id] = category;
      }

      final result = uniqueCategories.values.toList();

      debugPrint('TOTAL CATEGORIES LOADED: ${result.length}');

      return result;
    } on TimeoutException {
      debugPrint('CATEGORIES API TIMEOUT');
      throw Exception('Categories API ne 200 seconds mein response nahi diya.');
    } catch (e) {
      debugPrint('CATEGORIES API ERROR: $e');
      rethrow;
    }
  }
}
