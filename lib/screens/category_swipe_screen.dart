import 'package:flutter/material.dart';

import '../widgets/home_category_section.dart';
import 'service_detail_screen.dart';

/// Allows the user to move through category service screens by swiping left/right.
class CategorySwipeScreen extends StatefulWidget {
  final List<KaamdarCategory> categories;
  final int initialIndex;

  const CategorySwipeScreen({
    super.key,
    required this.categories,
    required this.initialIndex,
  });

  @override
  State<CategorySwipeScreen> createState() => _CategorySwipeScreenState();
}

class _CategorySwipeScreenState extends State<CategorySwipeScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.categories.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.categories.length - 1).toInt();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    if (index < 0 || index >= widget.categories.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.categories.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No categories available.')),
      );
    }

    return Scaffold(
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.categories.length,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);
        },
        itemBuilder: (context, index) {
          final category = widget.categories[index];
          return ServiceDetailScreen(
            serviceName: category.name,
            serviceIcon: category.icon,
            serviceColor: category.color,
            serviceImage: category.assetImage,
            serviceImageUrl: category.imageUrl,
            categoryId: category.id,
            categoryDescription: category.description,
          );
        },
      ),
      floatingActionButton: widget.categories.length > 1
          ? Padding(
              padding: const EdgeInsets.only(bottom: 62),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FloatingActionButton.small(
                    heroTag: 'category_previous',
                    onPressed: _currentIndex > 0
                        ? () => _goToPage(_currentIndex - 1)
                        : null,
                    child: const Icon(Icons.chevron_left_rounded),
                  ),
                  const SizedBox(width: 10),
                  FloatingActionButton.small(
                    heroTag: 'category_next',
                    onPressed: _currentIndex < widget.categories.length - 1
                        ? () => _goToPage(_currentIndex + 1)
                        : null,
                    child: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}
