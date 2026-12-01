import 'package:flutter/material.dart';
import '../services/services_api_service.dart';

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

/// Reusable service grid shown below the selected category tabs on Home.
/// This widget displays services, not categories.
class HomeCategorySection extends StatelessWidget {
  final List<KaamdarService> services;
  final String searchQuery;
  final double scale;
  final ValueChanged<KaamdarService> onServiceTap;

  const HomeCategorySection({
    super.key,
    required this.services,
    required this.searchQuery,
    required this.scale,
    required this.onServiceTap,
  });

  @override
  Widget build(BuildContext context) {
    final query = searchQuery.trim().toLowerCase();
    final filtered = services.where((service) {
      return service.name.toLowerCase().contains(query) ||
          service.shortDescription.toLowerCase().contains(query) ||
          service.description.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    if (filtered.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(28 * scale),
        child: const Center(child: Text('Is category mein abhi koi service nahi hai.')),
      );
    }

    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: EdgeInsets.fromLTRB(12 * scale, 0, 12 * scale, 22 * scale),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: filtered.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: width >= 600 ? 4 : 3,
          mainAxisSpacing: 10 * scale,
          crossAxisSpacing: 9 * scale,
          mainAxisExtent: 150 * scale,
        ),
        itemBuilder: (context, index) => _ServiceCard(
          service: filtered[index],
          scale: scale,
          onTap: () => onServiceTap(filtered[index]),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final KaamdarService service;
  final double scale;
  final VoidCallback onTap;

  const _ServiceCard({
    required this.service,
    required this.scale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = service.imageUrl?.trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16 * scale),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16 * scale),
        child: Container(
          padding: EdgeInsets.all(8 * scale),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16 * scale),
            border: Border.all(color: const Color(0xFFE4EBF3)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B1F3A).withValues(alpha: .055),
                blurRadius: 11 * scale,
                offset: Offset(0, 3 * scale),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11 * scale),
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFFF3F7FB),
                    padding: EdgeInsets.all(6 * scale),
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.home_repair_service_rounded,
                              size: 40 * scale,
                              color: const Color(0xFF1261A0),
                            ),
                          )
                        : Icon(
                            Icons.home_repair_service_rounded,
                            size: 40 * scale,
                            color: const Color(0xFF1261A0),
                          ),
                  ),
                ),
              ),
              SizedBox(height: 8 * scale),
              Text(
                service.name,
                maxLines: 2,
                textAlign: TextAlign.left,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5 * scale,
                  height: 1.18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0B1F3A),
                ),
              ),
              SizedBox(height: 7 * scale),
              Container(
                padding: EdgeInsets.symmetric(vertical: 6 * scale),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FB),
                  borderRadius: BorderRadius.circular(8 * scale),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'View services',
                      style: TextStyle(
                        fontSize: 9.5 * scale,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1261A0),
                      ),
                    ),
                    SizedBox(width: 3 * scale),
                    Icon(Icons.arrow_forward_rounded, size: 12 * scale, color: const Color(0xFF1261A0)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
