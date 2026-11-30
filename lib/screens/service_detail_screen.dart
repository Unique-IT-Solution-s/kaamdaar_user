import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../services/sub_services_api_service.dart';

/// Service details screen backed by sub-services for the selected service.
///
/// Keep the existing constructor parameters so existing HomeScreen navigation
/// can continue to open this screen without changing every call site.
class ServiceDetailScreen extends StatefulWidget {
  final String serviceName;
  final IconData serviceIcon;
  final Color serviceColor;
  final String? serviceImage;
  final String? serviceImageUrl;
  final String? categoryId; // Legacy parameter; no longer used for sub-service lookup.
  final String? serviceId;
  final String? categoryDescription;

  const ServiceDetailScreen({
    super.key,
    required this.serviceName,
    required this.serviceIcon,
    required this.serviceColor,
    this.serviceImage,
    this.serviceImageUrl,
    this.categoryId,
    this.serviceId,
    this.categoryDescription,
  });

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  List<KaamdarSubService> _subServices = [];
  KaamdarSubService? _selectedSubService;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSubServices();
  }

  Future<void> _loadSubServices() async {
    final serviceId = widget.serviceId?.trim();

    if (serviceId == null || serviceId.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Service ID is missing. Open this screen after selecting a service.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items =
          await SubServicesApiService.getAllSubServices(serviceId);

      if (!mounted) return;

      final sortedItems = [...items]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      setState(() {
        _subServices = sortedItems;
        _selectedSubService =
            sortedItems.isNotEmpty ? sortedItems.first : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _formatPrice(num price) {
    return price % 1 == 0
        ? price.toStringAsFixed(0)
        : price.toStringAsFixed(2);
  }

  Widget _serviceImage() {
    final networkUrl = widget.serviceImageUrl?.trim();

    if (networkUrl != null && networkUrl.isNotEmpty) {
      return Image.network(
        networkUrl,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _serviceAssetOrIcon(),
      );
    }

    return _serviceAssetOrIcon();
  }

  Widget _serviceAssetOrIcon() {
    final asset = widget.serviceImage?.trim();

    if (asset != null && asset.isNotEmpty) {
      return Image.asset(
        asset,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          widget.serviceIcon,
          color: widget.serviceColor,
          size: 66,
        ),
      );
    }

    return Icon(widget.serviceIcon, color: widget.serviceColor, size: 66);
  }

  void _bookSelectedService() {
    final item = _selectedSubService;

    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a service first.')),
      );
      return;
    }

    if (!item.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This service is currently unavailable.'),
        ),
      );
      return;
    }

    // Booking API / booking screen integration is not present in the supplied
    // source. Do not create a fake booking or claim that one was placed.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Service selected. Booking flow needs to be connected.'),
      ),
    );
  }

  Future<void> _scheduleSelectedService() async {
    final item = _selectedSubService;

    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a service first.')),
      );
      return;
    }

    if (!item.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This service is currently unavailable.'),
        ),
      );
      return;
    }

    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (time == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${item.name} selected for '
          '${date.day}/${date.month}/${date.year} at ${time.format(context)}. '
          'Booking flow needs to be connected.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF1261A0),
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FC),
        appBar: AppBar(
          backgroundColor: KaamdarColors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
          titleSpacing: 0,
          title: Text(
            widget.serviceName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: KaamdarColors.blue),
              )
            : _error != null
                ? _errorView()
                : _content(),
        bottomNavigationBar: _loading || _error != null
            ? null
            : _bottomActions(),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 42, color: Colors.blueGrey),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.blueGrey, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadSubServices,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    final selected = _selectedSubService;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Container(
          height: 176,
          width: double.infinity,
          color: const Color(0xFFEAF1F8),
          padding: const EdgeInsets.all(20),
          child: _serviceImage(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(
            widget.serviceName,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: KaamdarColors.navy,
            ),
          ),
        ),
        if ((widget.categoryDescription ?? '').trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Text(
              widget.categoryDescription!.trim(),
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF64748B),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Choose a service',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: KaamdarColors.navy,
                  ),
                ),
              ),
              Text(
                '${_subServices.length} available',
                style: const TextStyle(
                  color: Color(0xFF718096),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (_subServices.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Center(
              child: Text(
                'No sub-services found for this category.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.blueGrey),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: _subServices.map(_subServiceTile).toList(),
            ),
          ),
        if (selected != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: const Text(
              'About this service',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: KaamdarColors.navy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              selected.description.trim().isNotEmpty
                  ? selected.description
                  : selected.tagline,
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (selected.estimatedDurationMinutes > 0)
                  _infoChip(
                    Icons.schedule_rounded,
                    '${selected.estimatedDurationMinutes} min',
                  ),
                if (selected.unit.trim().isNotEmpty)
                  _infoChip(Icons.straighten_rounded, selected.unit),
                _infoChip(
                  selected.isActive
                      ? Icons.check_circle_outline_rounded
                      : Icons.pause_circle_outline_rounded,
                  selected.isActive ? 'Available' : 'Unavailable',
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _subServiceTile(KaamdarSubService item) {
    final isSelected = _selectedSubService?.id == item.id;
    final price = item.priceInRupees;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _selectedSubService = item),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? KaamdarColors.orange
                    : const Color(0xFFE2E8F0),
                width: isSelected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: item.imageUrl != null && item.imageUrl!.trim().isNotEmpty
                      ? Image.network(
                          item.imageUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.home_repair_service_rounded,
                            color: KaamdarColors.blue,
                          ),
                        )
                      : const Icon(
                          Icons.home_repair_service_rounded,
                          color: KaamdarColors.blue,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: KaamdarColors.navy,
                        ),
                      ),
                      if (item.tagline.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF718096),
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        price > 0 ? '₹${_formatPrice(price)}' : 'Price on request',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: KaamdarColors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: isSelected
                      ? KaamdarColors.orange
                      : const Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: KaamdarColors.blue),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KaamdarColors.navy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomActions() {
    final selected = _selectedSubService;
    final price = selected?.priceInRupees ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selected == null
                        ? 'Select a service'
                        : price > 0
                            ? '₹${_formatPrice(price)}'
                            : 'Price on request',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: KaamdarColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Selected price',
                    style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: selected == null || !selected.isActive
                    ? null
                    : _bookSelectedService,
                style: FilledButton.styleFrom(
                  backgroundColor: KaamdarColors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: const Text(
                  'Book Now',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
