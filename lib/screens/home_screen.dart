import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'booking_screen.dart';
import 'user_profile_screen.dart';
import '../services/user_session.dart';
import '../services/auth_api_service.dart';
import '../services/categories_api_service.dart';
import '../services/sub_services_api_service.dart';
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
        _categoriesLoading = false;
      });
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

  // Category tap opens a dedicated listing page, matching the reference flow.
  // Home UI remains unchanged; category data is fetched/cached on the listing page.
  Future<void> _openServiceDetail(KaamdarCategory category) async {
    if (!mounted) return;
    setState(() => _selectedCategoryId = category.id);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryServicesScreen(
          category: category,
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

            // Only the content below the category tabs scrolls.
            Expanded(
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  if (_selectedCategoryId == null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(18 * s, 18 * s, 18 * s, 8 * s),
                        child: Text(
                          'Our Services',
                          style: TextStyle(
                            fontSize: 18 * s,
                            fontWeight: FontWeight.w700,
                            color: KaamdarColors.navy,
                          ),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: _categoriesLoading
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: KaamdarColors.blue,
                              ),
                            ),
                          )
                        : _categoriesError != null
                            ? Padding(
                                padding: EdgeInsets.all(24 * s),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.wifi_off_rounded,
                                      color: Colors.blueGrey,
                                      size: 32,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _categoriesError!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.blueGrey,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    OutlinedButton.icon(
                                      onPressed: _loadCategories,
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Try Again'),
                                    ),
                                  ],
                                ),
                              )
                            : HomeCategorySection(
                                    categories: _categories,
                                    searchQuery: _searchQuery,
                                    scale: s,
                                    onCategoryTap: _openServiceDetail,
                                  ),
                  ),
                ],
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

    Widget tab({
      required String tabKey,
      required String label,
      required Widget iconWidget,
      required bool selected,
      required VoidCallback onTap,
    }) {
      final key = _categoryTabKeys.putIfAbsent(tabKey, () => GlobalKey());
      return SizedBox(
        key: key,
        width: 72 * s,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 23 * s, height: 23 * s, child: iconWidget),
                SizedBox(height: 4 * s),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 3 * s),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5 * s,
                      height: 1.1,
                      color: selected ? KaamdarColors.navy : const Color(0xFF718096),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                const Spacer(),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 2.5 * s,
                  width: selected ? 46 * s : 0,
                  decoration: BoxDecoration(
                    color: KaamdarColors.navy,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(4 * s)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 68 * s,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE9EEF4), width: 0.8)),
      ),
      child: SingleChildScrollView(
        controller: _categoryScrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            tab(
              tabKey: 'all',
              label: 'All',
              iconWidget: Icon(
                Icons.grid_view_rounded,
                size: 23 * s,
                color: selectedId == null ? KaamdarColors.navy : const Color(0xFF718096),
              ),
              selected: selectedId == null,
              onTap: () {
                setState(() {
                  _selectedCategoryId = null;
                });
                _scrollCategoryIntoView('all');
              },
            ),
            ..._categories.map(
              (category) => tab(
                tabKey: category.id,
                label: category.name,
                iconWidget: _categoryThumbnail(category, width: 23 * s, height: 23 * s),
                selected: selectedId == category.id,
                onTap: () => _openServiceDetail(category),
              ),
            ),
          ],
        ),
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



/// Dedicated category listing page. Keeps the existing KaamDaar service cards
/// and API contract, but gives the user a clear Home -> Category -> Service flow.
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
  late List<KaamdarSubService> _items;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _items = widget.cache[widget.category.id] ?? [];
    if (!widget.cache.containsKey(widget.category.id)) {
      _loadServices();
    }
  }

  Future<void> _loadServices() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await SubServicesApiService.getAllSubServicesByCategory(
        widget.category.id,
      );
      if (!mounted) return;
      widget.cache[widget.category.id] = result;
      setState(() {
        _items = result;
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

  void _openDetails(KaamdarSubService item, double scale) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubServiceDetailsScreen(item: item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = (size.width / 390).clamp(0.85, 1.2);
    final query = '';
    final visible = _items.where((item) =>
      '${item.name} ${item.tagline} ${item.description} ${item.parentServiceName}'
        .toLowerCase().contains(query)
    ).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: KaamdarColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(widget.category.name,
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 17 * scale, fontWeight: FontWeight.w700)),
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator(color: KaamdarColors.blue))
        : _error != null
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24 * scale),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.wifi_off_rounded, size: 34, color: Colors.blueGrey),
                  const SizedBox(height: 10),
                  Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.blueGrey)),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(onPressed: _loadServices,
                    icon: const Icon(Icons.refresh_rounded), label: const Text('Try Again')),
                ]),
              ),
            )
          : visible.isEmpty
            ? const Center(child: Text('No active services found.'))
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16 * scale, 16 * scale, 16 * scale, 10 * scale),
                      child: Row(children: [
                        Expanded(child: Text('Available Services',
                          style: TextStyle(fontSize: 18 * scale,
                            fontWeight: FontWeight.w800, color: KaamdarColors.navy))),
                        Text('${visible.length} services',
                          style: TextStyle(fontSize: 12 * scale, color: Colors.blueGrey)),
                      ]),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(12 * scale, 0, 12 * scale, 24 * scale),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 9 * scale,
                        mainAxisSpacing: 11 * scale,
                        mainAxisExtent: 160 * scale,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CategorySubServiceCard(
                          item: visible[index],
                          scale: scale,
                          onTap: () => _openDetails(visible[index], scale),
                        ),
                        childCount: visible.length,
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}

/// Full service detail route; system back returns to the category listing.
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
        backgroundColor: KaamdarColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Service Details'),
      ),
      body: ListView(
        padding: EdgeInsets.all(18 * scale),
        children: [
          Container(
            height: 190 * scale,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F7FB),
              borderRadius: BorderRadius.circular(18 * scale),
            ),
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
              ? Image.network(item.imageUrl!, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(Icons.home_repair_service_rounded,
                    size: 72 * scale, color: KaamdarColors.blue))
              : Icon(Icons.home_repair_service_rounded,
                  size: 72 * scale, color: KaamdarColors.blue),
          ),
          SizedBox(height: 18 * scale),
          Text(item.name, style: TextStyle(fontSize: 21 * scale,
            fontWeight: FontWeight.w800, color: KaamdarColors.navy)),
          if (item.parentServiceName.isNotEmpty) ...[
            SizedBox(height: 5 * scale),
            Text(item.parentServiceName, style: TextStyle(fontSize: 13 * scale,
              color: Colors.blueGrey)),
          ],
          SizedBox(height: 14 * scale),
          Text(price > 0 ? '₹${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}' : 'Price on request',
            style: TextStyle(fontSize: 23 * scale, fontWeight: FontWeight.w800,
              color: KaamdarColors.blue)),
          if (item.unit.isNotEmpty || item.estimatedDurationMinutes > 0) ...[
            SizedBox(height: 12 * scale),
            Row(children: [
              if (item.unit.isNotEmpty) Text(item.unit,
                style: TextStyle(fontSize: 12 * scale, color: Colors.blueGrey)),
              if (item.unit.isNotEmpty && item.estimatedDurationMinutes > 0)
                SizedBox(width: 14 * scale),
              if (item.estimatedDurationMinutes > 0) Icon(Icons.schedule_rounded,
                size: 16 * scale, color: Colors.blueGrey),
              if (item.estimatedDurationMinutes > 0) Text(' ${item.estimatedDurationMinutes} min',
                style: TextStyle(fontSize: 12 * scale, color: Colors.blueGrey)),
            ]),
          ],
          SizedBox(height: 18 * scale),
          Text('Description', style: TextStyle(fontSize: 16 * scale,
            fontWeight: FontWeight.w700, color: KaamdarColors.navy)),
          SizedBox(height: 7 * scale),
          Text(item.description.isEmpty ? 'No description available.' : item.description,
            style: TextStyle(fontSize: 14 * scale, height: 1.5,
              color: const Color(0xFF536273))),
        ],
      ),
    );
  }
}

/// Compact 3-column Blinkit-inspired card for category-level services.
class _CategorySubServiceCard extends StatelessWidget {
  final KaamdarSubService item;
  final double scale;
  final VoidCallback onTap;

  const _CategorySubServiceCard({
    required this.item,
    required this.scale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final price = item.priceInRupees;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14 * scale),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14 * scale),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14 * scale),
            border: Border.all(color: const Color(0xFFE7EDF3)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B1F3A).withOpacity(0.045),
                blurRadius: 7 * scale,
                offset: Offset(0, 2 * scale),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 58 * scale,
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFFF3F7FB),
                  padding: EdgeInsets.all(6 * scale),
                  child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                      ? Image.network(
                          item.imageUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.home_repair_service_rounded,
                            size: 34 * scale,
                            color: const Color(0xFF1261A0),
                          ),
                        )
                      : Icon(
                          Icons.home_repair_service_rounded,
                          size: 34 * scale,
                          color: const Color(0xFF1261A0),
                        ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(7 * scale, 5 * scale, 7 * scale, 6 * scale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5 * scale,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF172B45),
                      ),
                    ),
                    SizedBox(height: 2 * scale),
                    Text(
                      price > 0
                          ? '₹${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}'
                          : 'Price on request',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12 * scale,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1261A0),
                      ),
                    ),
                    SizedBox(height: 3 * scale),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(vertical: 4 * scale),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3FB),
                        borderRadius: BorderRadius.circular(7 * scale),
                      ),
                      child: Text(
                        'VIEW DETAILS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 8 * scale,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: const Color(0xFF1261A0),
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
    );
  }
}
