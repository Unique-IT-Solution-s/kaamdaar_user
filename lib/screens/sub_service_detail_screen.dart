import 'package:flutter/material.dart';

import '../services/sub_services_api_service.dart';

/// Professional detail page for a backend sub-service.
/// Pass [onBuyNow] to connect the CTA to the real booking flow.
class SubServiceDetailScreen extends StatelessWidget {
  final KaamdarSubService subService;
  final VoidCallback? onBuyNow;

  const SubServiceDetailScreen({
    super.key,
    required this.subService,
    this.onBuyNow,
  });

  static const Color _navy = Color(0xFF0B1F3A);
  static const Color _blue = Color(0xFF1261A0);
  static const Color _orange = Color(0xFFFF7A00);
  static const Color _muted = Color(0xFF64748B);
  static const Color _surface = Color(0xFFF5F8FC);

  String get _price {
    if (subService.basePrice <= 0) return 'Price on request';
    return '₹${subService.priceInRupees.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            leading: IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: _navy),
            ),
            title: const Text(
              'Service Details',
              style: TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            centerTitle: true,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heroImage(media.width),
                  const SizedBox(height: 22),
                  if (subService.parentServiceName.trim().isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3FB),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        subService.parentServiceName,
                        style: const TextStyle(
                          color: _blue,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 11),
                  Text(
                    subService.name,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 25,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subService.tagline.trim().isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      subService.tagline,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _pricePanel(),
                  const SizedBox(height: 22),
                  const Text(
                    'About this service',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    subService.description.trim().isNotEmpty
                        ? subService.description
                        : 'Service details will be updated soon.',
                    style: const TextStyle(
                      color: Color(0xFF526176),
                      fontSize: 14,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Service information',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _infoRow(
                    Icons.schedule_rounded,
                    'Estimated time',
                    subService.estimatedDurationMinutes > 0
                        ? '${subService.estimatedDurationMinutes} minutes'
                        : 'To be confirmed',
                  ),
                  if (subService.unit.trim().isNotEmpty)
                    _infoRow(
                      Icons.straighten_rounded,
                      'Service unit',
                      subService.unit,
                    ),
                  _infoRow(
                    Icons.verified_user_outlined,
                    'Service status',
                    subService.isActive ? 'Available' : 'Currently inactive',
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: _blue, size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Final service scope, availability and any extra charges can be confirmed before booking.',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(18, 12, 18, 12 + bottomInset * 0),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 18,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Starting from',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _price,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: subService.isActive ? onBuyNow : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _orange,
                      disabledBackgroundColor: const Color(0xFFCBD5E1),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Book Now',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroImage(double screenWidth) {
    return Container(
      width: double.infinity,
      height: (screenWidth * 0.58).clamp(190.0, 250.0),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: subService.imageUrl != null
          ? Image.network(
              subService.imageUrl!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _imageFallback(),
            )
          : _imageFallback(),
    );
  }

  Widget _imageFallback() {
    return const Center(
      child: Icon(
        Icons.home_repair_service_rounded,
        size: 76,
        color: Color(0xFF9AAEC3),
      ),
    );
  }

  Widget _pricePanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1F3A), Color(0xFF164B78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SERVICE PRICE',
                  style: TextStyle(
                    color: Color(0xFFBBD1E6),
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6),
              ],
            ),
          ),
          Text(
            _price,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Icon(icon, color: _blue, size: 20),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _navy,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
