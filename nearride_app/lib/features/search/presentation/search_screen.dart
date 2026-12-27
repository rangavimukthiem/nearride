import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/vehicle_listing.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import '../../../shared/widgets/state_views.dart';
import '../../listings/presentation/listing_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final controller = TextEditingController();
  List<VehicleListing> results = const [];
  bool loading = false;
  bool searched = false;
  String? error;

  String? category;
  String? listingType;
  bool acOnly = false;
  bool mostViewed = false;

  static const _quickTags = [
    'Toyota',
    'KDH Van',
    'Three Wheeler',
    'Car',
    'Lorry',
    'Driver',
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool get hasFilters =>
      category != null ||
      listingType != null ||
      acOnly ||
      mostViewed ||
      controller.text.trim().isNotEmpty;

  Future<void> search() async {
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      searched = true;
      error = null;
    });
    try {
      final items = await ref.read(listingRepositoryProvider).search(
            query: controller.text,
            category: category,
            listingType: listingType,
            hasAirConditioning: acOnly ? true : null,
            sort: mostViewed ? 'most_viewed' : null,
          );
      if (mounted) setState(() => results = items);
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'Could not search NearRide. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void clearAll() {
    controller.clear();
    setState(() {
      category = null;
      listingType = null;
      acOnly = false;
      mostViewed = false;
      searched = false;
      results = const [];
      error = null;
    });
  }

  Future<void> pickCategory() async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text(
              'Select vehicle category',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.apps_rounded),
            title: const Text('All vehicle categories'),
            trailing: category == null ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(sheetContext, ''),
          ),
          ...VehicleCategoryMeta.categories.entries.map(
            (entry) => ListTile(
              leading: Icon(VehicleCategoryMeta.iconForSlug(entry.key)),
              title: Text(entry.value),
              trailing:
                  category == entry.key ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(sheetContext, entry.key),
            ),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    setState(() => category = chosen.isEmpty ? null : chosen);
    search();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search vehicles')),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => search(),
                  decoration: InputDecoration(
                    hintText: 'Search model, brand, driver, van…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (controller.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear text',
                            onPressed: () {
                              controller.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close, size: 19),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: IconButton.filled(
                            tooltip: 'Search',
                            onPressed: loading ? null : search,
                            icon: const Icon(Icons.arrow_forward, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: Icon(
                            VehicleCategoryMeta.iconForSlug(category),
                            size: 16,
                            color: category != null ? AppTheme.primary : null,
                          ),
                          label: Text(
                            category == null
                                ? 'Category'
                                : VehicleCategoryMeta.categories[category] ??
                                    category!,
                          ),
                          backgroundColor:
                              category != null ? AppTheme.primarySoft : null,
                          onPressed: loading ? null : pickCategory,
                        ),
                      ),
                      ...VehicleCategoryMeta.listingTypeShort.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(entry.value),
                            selected: listingType == entry.key,
                            showCheckmark: false,
                            onSelected: loading
                                ? null
                                : (selected) {
                                    setState(() => listingType =
                                        selected ? entry.key : null);
                                    search();
                                  },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: const Icon(Icons.ac_unit, size: 15),
                          label: const Text('AC Only'),
                          selected: acOnly,
                          showCheckmark: false,
                          onSelected: loading
                              ? null
                              : (selected) {
                                  setState(() => acOnly = selected);
                                  search();
                                },
                        ),
                      ),
                      FilterChip(
                        avatar: const Icon(Icons.trending_up, size: 15),
                        label: const Text('Most viewed'),
                        selected: mostViewed,
                        showCheckmark: false,
                        onSelected: loading
                            ? null
                            : (selected) {
                                setState(() => mostViewed = selected);
                                search();
                              },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: const [ListingSkeletonList()],
                  )
                : error != null
                    ? ErrorStateView(message: error!, onRetry: search)
                    : !searched
                        ? ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              Text(
                                'Popular searches',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _quickTags
                                    .map(
                                      (tag) => ActionChip(
                                        avatar: const Icon(
                                          Icons.search,
                                          size: 16,
                                          color: AppTheme.primary,
                                        ),
                                        label: Text(tag),
                                        onPressed: () {
                                          controller.text = tag;
                                          search();
                                        },
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 36),
                              const EmptyStateView(
                                icon: Icons.manage_search_rounded,
                                title: 'Search across NearRide',
                                subtitle:
                                    'Find cars, vans, bikes, lorries, or drivers by keyword, category, or features.',
                              ),
                            ],
                          )
                        : results.isEmpty
                            ? EmptyStateView(
                                icon: Icons.search_off_rounded,
                                title: 'No matching vehicles',
                                subtitle:
                                    'Try a broader keyword or clear your active filters.',
                                actionLabel: hasFilters ? 'Clear filters' : null,
                                onAction: hasFilters ? clearAll : null,
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                itemCount: results.length + 1,
                                itemBuilder: (_, index) {
                                  if (index == 0) {
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Row(
                                        children: [
                                          Text(
                                            '${results.length} ${results.length == 1 ? 'result' : 'results'} found',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.mutedInk,
                                            ),
                                          ),
                                          const Spacer(),
                                          if (hasFilters)
                                            TextButton(
                                              onPressed: clearAll,
                                              child: const Text('Clear'),
                                            ),
                                        ],
                                      ),
                                    );
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: ListingCard(
                                      listing: results[index - 1],
                                    ),
                                  );
                                },
                              ),
          ),
        ],
      ),
    );
  }
}
