import 'package:flutter/material.dart';

/// Category model mapped from GET /api/v1/admin/categories.
class KaamdarCategory {
  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final String iconName;
  final bool isActive;
  final bool isFeatured;
  final int sortOrder;
  final int servicesCount;
  final String? price;
  final IconData icon;
  final Color color;
  final String? assetImage;

  const KaamdarCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.iconName,
    required this.isActive,
    required this.isFeatured,
    required this.sortOrder,
    required this.servicesCount,
    required this.icon,
    required this.color,
    this.price,
    this.assetImage,
  });

  factory KaamdarCategory.fromJson(Map<String, dynamic> json) {
    final name = (json['category_name'] ?? 'Service').toString();
    final rawIcon = json['icon'];

    // Backend may send icon as a URL string or as an object containing url.
    String? extractUrl(dynamic value) {
      if (value is String) {
        final candidate = value.trim();
        if (candidate.startsWith('https://') || candidate.startsWith('http://')) {
          return candidate;
        }
      }

      if (value is Map) {
        final candidate = value['url'] ??
            value['secure_url'] ??
            value['image_url'] ??
            value['src'];
        if (candidate is String && candidate.trim().isNotEmpty) {
          return candidate.trim();
        }
      }
      return null;
    }

    // Prefer the backend category icon; then category image fields.
    final imageUrl = extractUrl(rawIcon) ??
        extractUrl(json['icon_url']) ??
        extractUrl(json['image']) ??
        extractUrl(json['image_url']);

    // Keep a readable icon name for the existing MaterialIcon fallback.
    final iconName = rawIcon is String
        ? rawIcon
        : rawIcon is Map
            ? (rawIcon['name'] ?? rawIcon['icon'] ?? '').toString()
            : '';
    final iconAndColor = _categoryIcon(iconName, name);

    return KaamdarCategory(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: name,
      description: json['description']?.toString(),
      imageUrl: imageUrl,
      iconName: iconName,
      isActive: json['is_active'] == true,
      isFeatured: json['is_featured'] == true,
      sortOrder: int.tryParse('${json['sort_order'] ?? 999}') ?? 999,
      servicesCount: int.tryParse('${json['services_count'] ?? 0}') ?? 0,
      icon: iconAndColor.$1,
      color: iconAndColor.$2,
      assetImage: _categoryAsset(name),
    );
  }
}

(IconData, Color) _categoryIcon(String rawIcon, String name) {
  final value = ('$rawIcon $name').toLowerCase();
  if (value.contains('clean') || value.contains('house')) {
    return (Icons.cleaning_services_rounded, const Color(0xFF1261A0));
  }
  if (value.contains('truck') || value.contains('moving')) {
    return (Icons.local_shipping_rounded, const Color(0xFFFF7A00));
  }
  if (value.contains('plumb') || value.contains('water')) {
    return (Icons.plumbing_rounded, const Color(0xFF1261A0));
  }
  if (value.contains('paint')) {
    return (Icons.format_paint_rounded, const Color(0xFFFF7A00));
  }
  if (value.contains('salon') || value.contains('beauty')) {
    return (Icons.content_cut_rounded, const Color(0xFFFF7A00));
  }
  if (value.contains('electric')) {
    return (Icons.electrical_services_rounded, const Color(0xFF1261A0));
  }
  if (value.contains('carpent') || value.contains('wood')) {
    return (Icons.handyman_rounded, const Color(0xFF36A88B));
  }
  if (value.contains('pest')) {
    return (Icons.pest_control_rounded, const Color(0xFFFF7A00));
  }
  if (value.contains('purifier')) {
    return (Icons.water_drop_rounded, const Color(0xFF36A88B));
  }
  if (value.contains('ac') || value.contains('air')) {
    return (Icons.ac_unit_rounded, const Color(0xFF1261A0));
  }
  return (Icons.home_repair_service_rounded, const Color(0xFF1261A0));
}

String? _categoryAsset(String name) {
  final value = name.toLowerCase();
  if (value.contains('plumb')) return 'assets/services/plumber.png';
  if (value.contains('paint')) return 'assets/services/painter.png';
  if (value.contains('salon')) return 'assets/services/salon.png';
  if (value.contains('electric')) return 'assets/services/electrician.png';
  if (value.contains('clean')) return 'assets/services/home_cleaning.png';
  if (value.contains('carpent')) return 'assets/services/carpenter.png';
  if (value.contains('pest')) return 'assets/services/pest_control.png';
  if (value.contains('purifier')) return 'assets/services/water_purifier.png';
  if (value.contains('ac')) return 'assets/services/ac_service.png';
  return null;
}

class HomeCategorySection extends StatelessWidget {
  final List<KaamdarCategory> categories;
  final String searchQuery;
  final double scale;
  final ValueChanged<KaamdarCategory> onCategoryTap;

  const HomeCategorySection({
    super.key,
    required this.categories,
    required this.searchQuery,
    required this.scale,
    required this.onCategoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final query = searchQuery.trim().toLowerCase();
    final filtered = categories
        .where((category) => category.name.toLowerCase().contains(query))
        .toList();

    if (filtered.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(30 * scale),
        child: const Center(child: Text('No services found.')),
      );
    }

    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.0)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 * scale, 0, 16 * scale, 24 * scale),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filtered.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12 * scale,
            crossAxisSpacing: 10 * scale,
            mainAxisExtent: 172 * scale,
          ),
          itemBuilder: (context, index) => _CategoryCard(
            category: filtered[index],
            scale: scale,
            onTap: () => onCategoryTap(filtered[index]),
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final KaamdarCategory category;
  final double scale;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.category,
    required this.scale,
    required this.onTap,
  });

  Widget _image() {
    final url = category.imageUrl;
    if (url != null) {
      return Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    final asset = category.assetImage;
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Container(
        width: 56 * scale,
        height: 50 * scale,
        decoration: BoxDecoration(
          color: const Color(0xFFD5E1EE),
          borderRadius: BorderRadius.circular(26 * scale),
        ),
        child: Icon(category.icon, color: category.color, size: 26 * scale),
      );

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12 * scale),
      child: Container(
        padding: EdgeInsets.fromLTRB(8 * scale, 8 * scale, 8 * scale, 8 * scale),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12 * scale),
          border: Border.all(color: const Color(0xFFE0E8F1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6 * scale,
              offset: Offset(0, 2 * scale),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: SizedBox(
                  width: 65 * scale,
                  height: 65 * scale,
                  child: _image(),
                ),
              ),
            ),
            SizedBox(height: 4 * scale),
            SizedBox(
              width: double.infinity,
              child: Text(
                category.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5 * scale,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF263238),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: Text(
                category.price ?? 'View services',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: const Color(0xFF1261A0),
                  fontSize: category.price == null ? 10 * scale : 15 * scale,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star_rounded, color: const Color(0xFFFFB000), size: 12 * scale),
                SizedBox(width: 2 * scale),
                Flexible(
                  child: Text(
                    category.servicesCount > 0
                        ? '(${category.servicesCount} services)'
                        : '(Explore services)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 8 * scale, color: Colors.grey),
                  ),
                ),
              ],
            ),
            SizedBox(height: 6 * scale),
            SizedBox(
              width: double.infinity,
              height: 26 * scale,
              child: FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1261A0),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20 * scale),
                  ),
                ),
                child: Text(
                  'Book Now',
                  style: TextStyle(fontSize: 10 * scale, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
