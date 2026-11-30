import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_api_service.dart';
import '../widgets/home_category_section.dart';

class CategoriesApiService {
  CategoriesApiService._();

  // No is_active filter: fetch all categories, including inactive ones.
  static const String _endpoint =
      'http://192.168.1.20:4000/api/v1/admin/categories';

  static const int _pageSize = 10;
  static const Duration _timeout = Duration(seconds: 200);

  static int? _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static int? _readTotalPages(Map<dynamic, dynamic> decoded,
      Map<dynamic, dynamic> data) {
    final candidates = <dynamic>[
      if (data['pagination'] is Map)
        (data['pagination'] as Map)['total_pages'],
      if (data['pagination'] is Map)
        (data['pagination'] as Map)['totalPages'],
      if (data['pagination'] is Map)
        (data['pagination'] as Map)['pages'],
      if (decoded['pagination'] is Map)
        (decoded['pagination'] as Map)['total_pages'],
      if (decoded['pagination'] is Map)
        (decoded['pagination'] as Map)['totalPages'],
      if (data['meta'] is Map) (data['meta'] as Map)['totalPages'],
      if (data['meta'] is Map) (data['meta'] as Map)['total_pages'],
    ];

    for (final value in candidates) {
      final parsed = _readInt(value);
      if (parsed != null && parsed > 0) return parsed;
    }

    // Some APIs return total item count instead of total page count.
    final totalItemsCandidates = <dynamic>[
      if (data['pagination'] is Map)
        (data['pagination'] as Map)['total'],
      if (data['pagination'] is Map)
        (data['pagination'] as Map)['totalItems'],
      if (data['meta'] is Map) (data['meta'] as Map)['total'],
      data['total'],
    ];

    for (final value in totalItemsCandidates) {
      final totalItems = _readInt(value);
      if (totalItems != null && totalItems >= 0) {
        return (totalItems / _pageSize).ceil().clamp(1, 1 << 30);
      }
    }

    return null;
  }

  static Future<List<KaamdarCategory>> getAllCategories() async {
    final token = await AuthApiService.getAccessToken();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Login session token nahi mila. Please login again.');
    }

    try {
      final allCategories = <KaamdarCategory>[];
      var currentPage = 1;
      int? totalPages;
      var hasMorePages = true;

      // Safety guard prevents an accidental infinite pagination loop.
      const maxPages = 500;

      while (hasMorePages && currentPage <= maxPages) {
        final uri = Uri.parse(_endpoint).replace(
          queryParameters: {
            'page': currentPage.toString(),
            'limit': _pageSize.toString(),
          },
        );

        debugPrint('FETCHING CATEGORY PAGE: $currentPage | $uri');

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

        debugPrint('CATEGORY PAGE $currentPage STATUS: ${response.statusCode}');

        dynamic body;
        try {
          body = jsonDecode(response.body);
        } on FormatException {
          throw Exception('Server se valid JSON response nahi mila.');
        }

        if (body is! Map) {
          throw Exception('Invalid categories response format.');
        }

        final decoded = Map<String, dynamic>.from(body);

        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception(
            'HTTP ${response.statusCode}: '
            '${decoded['message'] ?? 'Categories fetch failed.'}',
          );
        }

        if (decoded['success'] == false) {
          throw Exception(
            decoded['message']?.toString() ?? 'Categories fetch failed.',
          );
        }

        final dynamic rawData = decoded['data'];
        if (rawData is! Map) {
          throw Exception('Invalid categories data.');
        }

        final data = Map<dynamic, dynamic>.from(rawData);
        final dynamic rawCategories =
            data['categories'] ?? data['data'] ?? decoded['categories'];

        if (rawCategories is! List) {
          throw Exception('Response mein categories list nahi mili.');
        }

        totalPages ??= _readTotalPages(decoded, data);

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
          'CATEGORY PAGE $currentPage LOADED: ${pageCategories.length}'
          ' | TOTAL SO FAR: ${allCategories.length}'
          ' | TOTAL PAGES: ${totalPages ?? 'not supplied'}',
        );

        // Keep paging if the current page is full, even if the API's
        // total_pages value is missing or incorrect. The next empty/short
        // page safely terminates the loop.
        hasMorePages = (totalPages != null && currentPage < totalPages!) ||
            pageCategories.length == _pageSize;

        // Empty page means there are no more records, even if metadata is wrong.
        if (pageCategories.isEmpty) {
          hasMorePages = false;
        }

        currentPage++;
      }

      final uniqueCategories = <String, KaamdarCategory>{};
      for (final category in allCategories) {
        uniqueCategories[category.id] = category;
      }

      final result = uniqueCategories.values.toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      debugPrint('TOTAL UNIQUE CATEGORIES LOADED: ${result.length}');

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
