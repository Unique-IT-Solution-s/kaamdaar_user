import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'booking_screen.dart';
import 'booking_flow_screen.dart';
import 'user_profile_screen.dart';
import '../services/user_session.dart';
import '../services/auth_api_service.dart';
import '../services/categories_api_service.dart';
import '../services/sub_services_api_service.dart';
import '../services/services_api_service.dart';
import '../widgets/provider_bottom_nav.dart';
import '../app_theme.dart';
import '../routes/app_routes.dart';
import '../widgets/home_category_section.dart';


class HomeScreen extends StatefulWidget {
  /// Called by MainNavigationScreen when a bottom tab is selected.
  final ValueChanged<int>? onTabSelected;

  const HomeScreen({super.key, this.onTabSelected});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime? _lastBackPress;
  String _location = 'Getting your location...';
  String _searchQuery = '';
  String? _selectedCategoryId;
  String? _profileAvatarUrl;
  List<KaamdarCategory> _categories = [];
  bool _categoriesLoading = true;
  String? _categoriesError;
  List<KaamdarService> _services = [];
  bool _servicesLoading = false;
  String? _servicesError;
  bool _servicesLoaded = false;
  final Map<String, List<KaamdarSubService>> _categorySubServicesCache = {};
  final ScrollController _categoryScrollController = ScrollController();
  final Map<String, GlobalKey> _categoryTabKeys = {};

  @override
  void dispose() {
    _categoryScrollController.dispose();
    super.dispose();
  }

  void _scrollCategoryIntoView(String key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tabContext = _categoryTabKeys[key]?.currentContext;
      if (tabContext == null) return;
      Scrollable.ensureVisible(
        tabContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.5,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
    _loadProfileAvatar();
    _loadCategories();
  }


  Future<void> _loadCategories() async {
    if (mounted) {
      setState(() {
        _categoriesLoading = true;
        _categoriesError = null;
      });
    }

    try {
      final categories = await CategoriesApiService.getAllCategories();
      if (!mounted) return;
      setState(() {
        // Inactive categories should not be visible to customers.
        _categories = categories.where((category) => category.isActive).toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        _selectedCategoryId ??= _categories.isNotEmpty ? _categories.first.id : null;
        _categoriesLoading = false;
      });
      await _loadHomeServices();
    } catch (e) {
      debugPrint('Categories load failed: $e');
      if (!mounted) return;
      setState(() {
        _categoriesError = e.toString().replaceFirst('Exception: ', '');
        _categoriesLoading = false;
      });
    }
  }

  Future<void> _loadProfileAvatar() async {
    try {
      final cachedUser = await UserSession.getUser();
      final image = cachedUser['profile_image'];
      final url = image is Map ? image['url']?.toString() : image?.toString();
      if (!mounted) return;
      setState(() {
        _profileAvatarUrl = (url == null || url.trim().isEmpty) ? null : url.trim();
      });
    } catch (e) {
      debugPrint('Profile photo load failed: $e');
    }
  }

  Future<void> _openProfile() async {
    // When HomeScreen is hosted by MainNavigationScreen, switch tabs instead
    // of pushing another Profile route (prevents duplicate screens/flicker).
    if (widget.onTabSelected != null) {
      widget.onTabSelected!(2);
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UserProfileScreen()),
    );
    if (!mounted) return;
    await _loadProfileAvatar();
  }

  void _onBottomNavTap(int index) {
    if (index == 0) return;
    if (widget.onTabSelected != null) {
      widget.onTabSelected!(index);
      return;
    }

    // Fallback for cases where HomeScreen is opened outside the shared tabs.
    if (index == 1) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const BookingScreen()),
      );
    } else if (index == 2) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const UserProfileScreen()),
      );
    }
  }

  // ───────────── LOCATION ─────────────
  Future<void> _loadCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();

      if (!enabled) {
        if (mounted) setState(() => _location = 'Location is turned off');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _location = 'Select your location');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      // Geocoding 5.x API
      final geocoding = Geocoding();

      final placemarks = await geocoding.placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty && mounted) {
        final place = placemarks.first;

        final parts = <String?>[
          place.subLocality,
          place.locality,
          place.postalCode,
          place.administrativeArea,
        ]
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList();

        setState(() {
          _location = parts.isEmpty ? 'Location detected' : parts.join(', ');
        });
      }
    } catch (e) {
      debugPrint('Location error: $e');
      if (mounted) setState(() => _location = 'Tap to set location');
    }
  }

  // ───────────── BACK BUTTON ─────────────
  void _handleBack() {
    final now = DateTime.now();

    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit app'),
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  // ───────────── LOGOUT ─────────────
  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await AuthApiService.logout();
      await UserSession.clearUser();
      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
      );
    } catch (e) {
      debugPrint('Logout error: $e');
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logout failed. Please try again.')),
      );
    }
  }

  // ───────────── BOOK SERVICE ─────────────
  void _bookService(String name) {
    // Banner button: show a scrollable service picker.
    if (name == 'General') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black54,
        builder: (sheetContext) {
          final screenHeight = MediaQuery.sizeOf(sheetContext).height;
          return Container(
            height: screenHeight * 0.82,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5DCE5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 18, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Choose a Service',
                              style: TextStyle(
                                color: Color(0xFF0B1F3A),
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Select the service you need',
                              style: TextStyle(
                                color: Colors.blueGrey.shade500,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          foregroundColor: const Color(0xFF0B1F3A),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE9EEF3)),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final service = _categories[index];
                      return Material(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _openServiceDetail(service);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: service.color.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: _categoryThumbnail(service, width: 46, height: 46),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    service.name,
                                    style: const TextStyle(
                                      color: Color(0xFF172B45),
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  service.price ?? 'View services',
                                  style: const TextStyle(
                                    color: Color(0xFF1261A0),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Color(0xFF8291A3),
                                  size: 23,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
      return;
    }

    final service = _categories.firstWhere(
      (item) => item.name == name,
    );

    _openServiceDetail(service);
  }

  // Selecting a top category filters services in-place on Home.
  void _openServiceDetail(KaamdarCategory category) {
    setState(() => _selectedCategoryId = category.id);
    _scrollCategoryIntoView(category.id);
  }

  Future<void> _loadHomeServices() async {
    if (_servicesLoading) return;
    setState(() {
      _servicesLoading = true;
      _servicesError = null;
    });
    try {
      final result = await ServicesApiService.getAllServices();
      if (!mounted) return;
      setState(() {
        _services = result.where((service) => service.isActive).toList();
        _servicesLoaded = true;
        _servicesLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _servicesError = e.toString().replaceFirst('Exception: ', '');
        _servicesLoading = false;
      });
    }
  }

  void _openServiceSubServices(KaamdarService service, List<KaamdarService> categoryServices) {
    final category = _categories.firstWhere(
      (item) => item.id == _selectedCategoryId,
      orElse: () => _categories.first,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceSubServicesScreen(
          category: category,
          services: categoryServices,
          initialService: service,
          cache: _categorySubServicesCache,
        ),
      ),
    );
  }

  Widget _categoryThumbnail(
    KaamdarCategory category, {
    required double width,
    required double height,
  }) {
    final imageUrl = category.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          category.icon,
          color: category.color,
          size: 24,
        ),
      );
    }
    if (category.assetImage != null && category.assetImage!.isNotEmpty) {
      return Image.asset(
        category.assetImage!,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          category.icon,
          color: category.color,
          size: 24,
        ),
      );
    }
    return Icon(category.icon, color: category.color, size: 24);
  }

  // ───────────── BUILD ─────────────
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final double s = (size.width / 390).clamp(0.85, 1.2);


    return PopScope(
      // MainNavigationScreen owns back handling when this is a tab child.
      canPop: widget.onTabSelected != null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.onTabSelected == null) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            // Fixed header: location and profile stay visible.
            _header(s),

            // Fixed banner and search bar: they do not move while scrolling.
            _banner(s),
            _searchBar(s),

            // Fixed horizontal category tabs, just like the reference design.
            _categoryTabs(s),

            // Only backend services for the selected category are shown here.
            Expanded(
              child: Builder(
                builder: (context) {
                  final selectedCategories = _categories.where((c) => c.id == _selectedCategoryId).toList();
                  final category = selectedCategories.isEmpty ? null : selectedCategories.first;
                  final categoryServices = _services.where((service) =>
                    service.categoryId == _selectedCategoryId &&
                    service.name.toLowerCase().contains(_searchQuery.toLowerCase())
                  ).toList();

                  if (_categoriesLoading || (_servicesLoading && !_servicesLoaded)) {
                    return const Center(child: CircularProgressIndicator(color: KaamdarColors.blue));
                  }
                  if (_categoriesError != null) {
                    return _screenMessage(icon: Icons.wifi_off_rounded, message: _categoriesError!,
                      action: TextButton.icon(onPressed: _loadCategories, icon: const Icon(Icons.refresh), label: const Text('Retry')));
                  }
                  if (_servicesError != null) {
                    return _screenMessage(icon: Icons.wifi_off_rounded, message: _servicesError!,
                      action: TextButton.icon(onPressed: _loadHomeServices, icon: const Icon(Icons.refresh), label: const Text('Retry')));
                  }
                  if (category == null) {
                    return _screenMessage(icon: Icons.category_outlined, message: 'Abhi koi active category available nahi hai.');
                  }
                  if (categoryServices.isEmpty) {
                    return _screenMessage(icon: Icons.home_repair_service_outlined,
                      message: 'Is category mein abhi koi active service available nahi hai.');
                  }
                  return CustomScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16 * s, 15 * s, 16 * s, 10 * s),
                          child: Row(children: [
                            Expanded(child: Text('${category.name} Services',
                              style: TextStyle(fontSize: 18 * s, fontWeight: FontWeight.w800, color: KaamdarColors.navy))),
                            Text('${categoryServices.length} services', style: TextStyle(fontSize: 11 * s, color: Colors.blueGrey)),
                          ]),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: HomeCategorySection(
                          services: categoryServices,
                          searchQuery: _searchQuery,
                          scale: s,
                          onServiceTap: (service) =>
                              _openServiceSubServices(service, categoryServices),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: KaamdarBottomNav(
          currentIndex: 0,
          onTap: _onBottomNavTap,
        ),
      ),
    );
  }

  // ───────────── HORIZONTAL CATEGORY TABS ─────────────
  Widget _categoryTabs(double s) {
    final selectedId = _selectedCategoryId;

    return Container(
      height: 82 * s,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFEAF0F6))),
      ),
      child: ListView.separated(
        controller: _categoryScrollController,
        padding: EdgeInsets.symmetric(horizontal: 13 * s, vertical: 8 * s),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => SizedBox(width: 9 * s),
        itemBuilder: (context, index) {
          final category = _categories[index];
          final selected = selectedId == category.id;
          final key = _categoryTabKeys.putIfAbsent(category.id, () => GlobalKey());
          return SizedBox(
            key: key,
            width: 68 * s,
            child: Material(
              color: selected ? const Color(0xFFEAF3FB) : Colors.transparent,
              borderRadius: BorderRadius.circular(13 * s),
              child: InkWell(
                borderRadius: BorderRadius.circular(13 * s),
                onTap: () => _openServiceDetail(category),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.symmetric(horizontal: 4 * s, vertical: 4 * s),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13 * s),
                    border: Border.all(
                      color: selected ? const Color(0xFFB9D8F2) : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 39 * s,
                        height: 39 * s,
                        padding: EdgeInsets.all(6 * s),
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : const Color(0xFFF2F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: _categoryThumbnail(category, width: 27 * s, height: 27 * s),
                      ),
                      SizedBox(height: 4 * s),
                      Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 9.5 * s,
                          height: 1.05,
                          color: selected ? KaamdarColors.blue : const Color(0xFF65758B),
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ───────────── HEADER ─────────────
  Widget _header(double s) {
    return Container(
      width: double.infinity,
      color: KaamdarColors.blue,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 76 * s,
          padding: EdgeInsets.symmetric(horizontal: 16 * s),
          child: Row(
            children: [
              InkWell(
                onTap: _loadCurrentLocation,
                customBorder: const CircleBorder(),
                child: CircleAvatar(
                  radius: 21 * s,
                  backgroundColor: const Color(0xFF315EAE),
                  child: Icon(
                    Icons.location_on_outlined,
                    color: Colors.white,
                    size: 26 * s,
                  ),
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: InkWell(
                  onTap: _loadCurrentLocation,
                  child: Text(
                    _location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5 * s,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8 * s),
              InkWell(
                onTap: _openProfile,
                customBorder: const CircleBorder(),
                child: CircleAvatar(
                  radius: 21 * s,
                  backgroundColor: Colors.white,
                  child: ClipOval(
                    child: _profileAvatarUrl != null
                        ? Image.network(
                            _profileAvatarUrl!,
                            width: 42 * s,
                            height: 42 * s,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.person_rounded,
                              color: KaamdarColors.blue,
                              size: 27 * s,
                            ),
                          )
                        : Icon(
                            Icons.person_rounded,
                            color: KaamdarColors.blue,
                            size: 27 * s,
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

  // ───────────── BANNER ─────────────
  Widget _banner(double s) {
    return Container(
      height: 150 * s,
      margin: EdgeInsets.fromLTRB(16 * s, 12 * s, 16 * s, 0),
      padding: EdgeInsets.fromLTRB(4 * s, 8 * s, 8 * s, 8 * s),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Ghar ka har kaam\nTurant karo with\n',
                        style: TextStyle(
                          color: const Color(0xFF1261A0),
                          fontSize: 18 * s,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      TextSpan(
                        text: 'kaamdaar',
                        style: TextStyle(
                          color: const Color(0xFFFF7A00),
                          fontSize: 18 * s,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10 * s),
                SizedBox(
                  height: 32 * s,
                  child: FilledButton(
                    onPressed: () => _bookService('General'),
                    style: FilledButton.styleFrom(
                      backgroundColor: KaamdarColors.orange,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 16 * s),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20 * s),
                      ),
                    ),
                    child: Text(
                      'Book Now',
                      style: TextStyle(
                        fontSize: 12 * s,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Image.asset(
              'assets/images/home_banner.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.engineering_rounded,
                color: KaamdarColors.orange,
                size: 80 * s,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── SEARCH BAR ─────────────
  Widget _searchBar(double s) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18 * s, 14 * s, 18 * s,15*s),
      child: Container(
        height: 50 * s,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30 * s),
          border: Border.all(color: KaamdarColors.orange, width: 1.5),
        ),
        child: TextField(
          onChanged: (v) => setState(() => _searchQuery = v),
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 15 * s, color: KaamdarColors.navy),
          decoration: InputDecoration(
            hintText: 'Search',
            hintStyle: TextStyle(color: Colors.grey.shade600, fontSize: 15 * s),
            prefixIcon: Icon(Icons.search, size: 23 * s, color: Colors.grey.shade600),
            suffixIcon: Icon(Icons.mic_none_rounded, size: 23 * s, color: Colors.grey.shade600),
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(vertical: 14 * s),
          ),
        ),
      ),
    );
  }

}



/// Category screen: shows only backend services belonging to this category.
class CategoryServicesScreen extends StatefulWidget {
  final KaamdarCategory category;
  final Map<String, List<KaamdarSubService>> cache;

  const CategoryServicesScreen({
    super.key,
    required this.category,
    required this.cache,
  });

  @override
  State<CategoryServicesScreen> createState() => _CategoryServicesScreenState();
}

class _CategoryServicesScreenState extends State<CategoryServicesScreen> {
  List<KaamdarService> _services = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final allServices = await ServicesApiService.getAllServices();
      if (!mounted) return;

      final categoryServices = allServices
          .where((service) =>
              service.isActive && service.categoryId == widget.category.id)
          .toList();

      setState(() {
        _services = categoryServices;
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

  void _openService(KaamdarService service) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceSubServicesScreen(
          category: widget.category,
          services: _services,
          initialService: service,
          cache: widget.cache,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = (MediaQuery.sizeOf(context).width / 390).clamp(0.85, 1.2);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        scrolledUnderElevation: 0,
        foregroundColor: const Color(0xFF0B1F3A),
        elevation: 0,
        title: Text(
          '${widget.category.name} Services',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: KaamdarColors.blue))
          : _error != null
              ? _screenMessage(
                  icon: Icons.wifi_off_rounded,
                  message: _error!,
                  action: OutlinedButton.icon(
                    onPressed: _loadServices,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try Again'),
                  ),
                )
              : _services.isEmpty
                  ? _screenMessage(
                      icon: Icons.home_repair_service_outlined,
                      message: 'Is category mein abhi koi active service available nahi hai.',
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16 * scale, 18 * scale, 16 * scale, 12 * scale),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Choose a service',
                                    style: TextStyle(
                                      fontSize: 19 * scale,
                                      fontWeight: FontWeight.w800,
                                      color: KaamdarColors.navy,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_services.length} services',
                                  style: TextStyle(fontSize: 12 * scale, color: Colors.blueGrey),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(14 * scale, 0, 14 * scale, 24 * scale),
                          sliver: SliverGrid(
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12 * scale,
                              mainAxisSpacing: 12 * scale,
                              mainAxisExtent: 184 * scale,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _ServiceChoiceCard(
                                service: _services[index],
                                scale: scale,
                                onTap: () => _openService(_services[index]),
                              ),
                              childCount: _services.length,
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}

/// Service page: left rail switches between services; right side shows only
/// the sub-services belonging to the currently selected service.
class ServiceSubServicesScreen extends StatefulWidget {
  final KaamdarCategory category;
  final List<KaamdarService> services;
  final KaamdarService initialService;
  final Map<String, List<KaamdarSubService>> cache;

  const ServiceSubServicesScreen({
    super.key,
    required this.category,
    required this.services,
    required this.initialService,
    required this.cache,
  });

  @override
  State<ServiceSubServicesScreen> createState() => _ServiceSubServicesScreenState();
}

class _ServiceSubServicesScreenState extends State<ServiceSubServicesScreen> {
  late KaamdarService _selectedService;
  List<KaamdarSubService> _subServices = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedService = widget.initialService;
    _loadSubServices();
  }

  Future<void> _loadSubServices() async {
    final serviceId = _selectedService.id;
    final cached = widget.cache[serviceId];
    if (cached != null) {
      setState(() {
        _subServices = cached;
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _subServices = [];
    });

    try {
      final result = await SubServicesApiService.getAllSubServices(serviceId);
      if (!mounted || _selectedService.id != serviceId) return;
      widget.cache[serviceId] = result;
      setState(() {
        _subServices = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _selectedService.id != serviceId) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _selectService(KaamdarService service) {
    if (service.id == _selectedService.id) return;
    setState(() {
      _selectedService = service;
      _subServices = [];
      _loading = true;
      _error = null;
    });
    _loadSubServices();
  }

  void _openSubService(KaamdarSubService item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SubServiceDetailsScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scale = (width / 390).clamp(0.85, 1.2);
    final railWidth = (width * 0.245).clamp(84.0, 104.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        scrolledUnderElevation: 0,
        foregroundColor: const Color(0xFF0B1F3A),
        elevation: 0,
        title: Text(
          _selectedService.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: Row(
        children: [
          SizedBox(
            width: railWidth,
            child: Container(
              color: const Color(0xFFF4F7FB),
              child: ListView.separated(
                padding: EdgeInsets.symmetric(vertical: 10 * scale),
                itemCount: widget.services.length,
                separatorBuilder: (_, __) => SizedBox(height: 5 * scale),
                itemBuilder: (context, index) {
                  final service = widget.services[index];
                  final selected = service.id == _selectedService.id;
                  return InkWell(
                    onTap: () => _selectService(service),
                    child: SizedBox(
                      height: 101 * scale,
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 4,
                            height: selected ? 78 * scale : 0,
                            decoration: const BoxDecoration(
                              color: Color(0xFF1261A0),
                              borderRadius: BorderRadius.horizontal(right: Radius.circular(5)),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 5 * scale),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 57 * scale,
                                    height: 57 * scale,
                                    padding: EdgeInsets.all(5 * scale),
                                    decoration: BoxDecoration(
                                      color: selected ? const Color(0xFFE2F0FC) : Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected ? const Color(0xFF1261A0) : const Color(0xFFE5EAF0),
                                      ),
                                    ),
                                    child: _serviceImage(service, 42 * scale),
                                  ),
                                  SizedBox(height: 5 * scale),
                                  Text(
                                    service.name,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5 * scale,
                                      height: 1.12,
                                      color: selected ? KaamdarColors.navy : const Color(0xFF718096),
                                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFE8EDF3)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(11 * scale, 15 * scale, 10 * scale, 11 * scale),
                  child: Text(
                    _selectedService.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: KaamdarColors.navy,
                      fontSize: 16 * scale,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator(color: KaamdarColors.blue))
                      : _error != null
                          ? _screenMessage(
                              icon: Icons.wifi_off_rounded,
                              message: _error!,
                              action: TextButton.icon(
                                onPressed: _loadSubServices,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Retry'),
                              ),
                            )
                          : _subServices.isEmpty
                              ? _screenMessage(
                                  icon: Icons.inbox_outlined,
                                  message: 'Is service ke sub-services abhi available nahi hain.',
                                )
                              : GridView.builder(
                                  padding: EdgeInsets.fromLTRB(9 * scale, 0, 9 * scale, 20 * scale),
                                  itemCount: _subServices.length,
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 8 * scale,
                                    mainAxisSpacing: 10 * scale,
                                    mainAxisExtent: 166 * scale,
                                  ),
                                  itemBuilder: (context, index) => _SubServiceMiniCard(
                                    item: _subServices[index],
                                    scale: scale,
                                    onTap: () => _openSubService(_subServices[index]),
                                  ),
                                ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _serviceImage(KaamdarService service, double size) {
  final url = service.imageUrl?.trim();
  if (url != null && url.isNotEmpty) {
    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Icon(Icons.home_repair_service_rounded, size: size * .65, color: KaamdarColors.blue),
      ),
    );
  }
  return Icon(Icons.home_repair_service_rounded, size: size * .65, color: KaamdarColors.blue);
}

Widget _screenMessage({required IconData icon, required String message, Widget? action}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: Colors.blueGrey),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.blueGrey, height: 1.4)),
          if (action != null) ...[const SizedBox(height: 12), action],
        ],
      ),
    ),
  );
}

class _ServiceChoiceCard extends StatelessWidget {
  final KaamdarService service;
  final double scale;
  final VoidCallback onTap;

  const _ServiceChoiceCard({required this.service, required this.scale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15 * scale),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15 * scale),
        child: Container(
          padding: EdgeInsets.all(10 * scale),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15 * scale),
            border: Border.all(color: const Color(0xFFE5EAF0)),
            boxShadow: [BoxShadow(color: const Color(0xFF0B1F3A).withValues(alpha: .04), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Column(
            children: [
              Expanded(child: _serviceImage(service, 82 * scale)),
              SizedBox(height: 7 * scale),
              Text(service.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12 * scale, fontWeight: FontWeight.w700, color: KaamdarColors.navy)),
              SizedBox(height: 7 * scale),
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 6 * scale),
                decoration: BoxDecoration(color: const Color(0xFFEAF3FB), borderRadius: BorderRadius.circular(8 * scale)),
                child: Text('VIEW SERVICES', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.blue)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _SubServiceMiniCard extends StatelessWidget {
  final KaamdarSubService item;
  final double scale;
  final VoidCallback onTap;

  const _SubServiceMiniCard({required this.item, required this.scale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final imageUrl = item.imageUrl?.trim();
    final price = item.priceInRupees;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15 * scale),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15 * scale),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13 * scale),
            border: Border.all(color: const Color(0xFFE2EAF2)),
            boxShadow: [BoxShadow(color: const Color(0xFF0B1F3A).withValues(alpha: .045), blurRadius: 9, offset: const Offset(0, 3))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFFF3F7FB),
                  padding: EdgeInsets.all(7 * scale),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(imageUrl, fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Icon(Icons.home_repair_service_rounded, size: 38 * scale, color: KaamdarColors.blue))
                      : Icon(Icons.home_repair_service_rounded, size: 38 * scale, color: KaamdarColors.blue),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(7 * scale, 6 * scale, 7 * scale, 7 * scale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5 * scale, height: 1.15, fontWeight: FontWeight.w700, color: KaamdarColors.navy)),
                    SizedBox(height: 4 * scale),
                    Text(price > 0 ? '₹${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}' : 'Price on request',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.blue)),
                    SizedBox(height: 5 * scale),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(vertical: 5 * scale),
                      decoration: BoxDecoration(color: const Color(0xFFEAF3FB), borderRadius: BorderRadius.circular(7 * scale)),
                      child: Text('VIEW DETAILS', textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 8 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.blue)),
                    ),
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

class SubServiceDetailsScreen extends StatelessWidget {
  final KaamdarSubService item;
  const SubServiceDetailsScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final scale = (MediaQuery.sizeOf(context).width / 390).clamp(0.85, 1.2);
    final price = item.priceInRupees;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: KaamdarColors.navy,
        elevation: 0,
        title: const Text('Service Details', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: EdgeInsets.all(18 * scale),
        children: [
          Container(
            height: 200 * scale,
            decoration: BoxDecoration(color: const Color(0xFFF3F7FB), borderRadius: BorderRadius.circular(18 * scale)),
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                ? Image.network(item.imageUrl!, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(Icons.home_repair_service_rounded, size: 72 * scale, color: KaamdarColors.blue))
                : Icon(Icons.home_repair_service_rounded, size: 72 * scale, color: KaamdarColors.blue),
          ),
          SizedBox(height: 18 * scale),
          Text(item.name, style: TextStyle(fontSize: 22 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.navy)),
          if (item.parentServiceName.isNotEmpty) ...[
            SizedBox(height: 5 * scale),
            Text(item.parentServiceName, style: TextStyle(fontSize: 13 * scale, color: Colors.blueGrey)),
          ],
          SizedBox(height: 12 * scale),
          Text(price > 0 ? '₹${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}' : 'Price on request',
            style: TextStyle(fontSize: 24 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.blue)),
          if (item.tagline.trim().isNotEmpty) ...[
            SizedBox(height: 8 * scale),
            Text(item.tagline, style: TextStyle(fontSize: 14 * scale, color: Colors.blueGrey)),
          ],
          if (item.unit.isNotEmpty || item.estimatedDurationMinutes > 0) ...[
            SizedBox(height: 14 * scale),
            Wrap(spacing: 8, children: [
              if (item.unit.isNotEmpty) Chip(label: Text(item.unit)),
              if (item.estimatedDurationMinutes > 0) Chip(label: Text('${item.estimatedDurationMinutes} min')),
            ]),
          ],
          SizedBox(height: 18 * scale),
          Text('Description', style: TextStyle(fontSize: 17 * scale, fontWeight: FontWeight.w800, color: KaamdarColors.navy)),
          SizedBox(height: 7 * scale),
          Text(item.description.isEmpty ? 'No description available.' : item.description,
            style: TextStyle(fontSize: 14 * scale, height: 1.5, color: const Color(0xFF536273))),
          SizedBox(height: 24 * scale),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: EdgeInsets.fromLTRB(18 * scale, 10 * scale, 18 * scale, 14 * scale),
        child: SizedBox(
          width: double.infinity,
          height: 52 * scale,
          child: FilledButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingFlowScreen(item: item),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: KaamdarColors.orange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14 * scale),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text(
              'Book This Service',
              style: TextStyle(
                fontSize: 15 * scale,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
