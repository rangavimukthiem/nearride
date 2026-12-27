import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/location_service.dart';
import '../../../core/services/token_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/vehicle_listing.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import '../../../shared/widgets/state_views.dart';
import '../../listings/presentation/listing_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<VehicleListing> items = const [];
  bool loading = true;
  String? message;
  String? errorMessage;
  double radius = 15;
  String? category;
  String? listingType;
  bool isProvider = false;
  bool providerAvailable = true;
  bool updatingAvailability = false;

  @override
  void initState() {
    super.initState();
    load();
    loadProviderAvailability();
  }

  Future<void> loadProviderAvailability() async {
    final token = await const TokenStore().access();
    if (token == null || token.isEmpty) return;
    try {
      final dio = ref.read(apiProvider).dio;
      final me = await dio.get('/auth/me');
      final provider = me.data['data']['isProvider'] == true ||
          me.data['data']['isProvider'] == 1;
      if (!provider) return;
      final response = await dio.get('/provider/availability');
      if (mounted) {
        setState(() {
          isProvider = true;
          providerAvailable = response.data['data']['isAvailable'] == true ||
              response.data['data']['isAvailable'] == 1;
        });
      }
    } catch (_) {
      // Feed stays usable if provider status cannot be fetched.
    }
  }

  Future<void> setProviderAvailability(bool value) async {
    setState(() => updatingAvailability = true);
    try {
      final response = await ref.read(apiProvider).dio.patch(
        '/provider/availability',
        data: {'isAvailable': value},
      );
      if (mounted) {
        setState(() => providerAvailable = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] as String)),
        );
        await load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update availability. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => updatingAvailability = false);
    }
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        message = null;
        errorMessage = null;
      });
    }
    final location = await LocationService().current();
    final latitude = location.position?.latitude ?? 6.9271;
    final longitude = location.position?.longitude ?? 79.8612;
    if (location.position == null) {
      message = '${location.message} Showing results near Colombo.';
    }
    try {
      final result = await ref.read(listingRepositoryProvider).nearby(
            latitude: latitude,
            longitude: longitude,
            radius: radius,
            category: category,
            type: listingType,
          );
      if (mounted) setState(() => items = result);
    } catch (_) {
      if (mounted) {
        setState(() => errorMessage =
            'Could not reach the NearRide API. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool get hasActiveFilters =>
      category != null || listingType != null || radius != 15;

  void resetFilters() {
    setState(() {
      category = null;
      listingType = null;
      radius = 15;
    });
    load();
  }

  Future<void> openRadiusSheet() async {
    double tempRadius = radius;
    final selected = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Search radius',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Show vehicles within ${tempRadius.round()} km of your location',
                style: const TextStyle(color: AppTheme.mutedInk),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [5, 10, 15, 25, 50, 100]
                    .map(
                      (preset) => ChoiceChip(
                        label: Text('$preset km'),
                        selected: tempRadius.round() == preset,
                        onSelected: (_) => setModalState(
                            () => tempRadius = preset.toDouble()),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              Slider(
                value: tempRadius,
                min: 1,
                max: 100,
                divisions: 99,
                label: '${tempRadius.round()} km',
                onChanged: (value) => setModalState(() => tempRadius = value),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(tempRadius),
                  child: Text('Show vehicles within ${tempRadius.round()} km'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != radius) {
      setState(() => radius = selected);
      load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppTheme.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.route,
                color: AppTheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NearRide',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: AppTheme.ink,
                  ),
                ),
                Text(
                  'Vehicles & drivers nearby',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.mutedInk,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (isProvider)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: updatingAvailability
                    ? null
                    : () => setProviderAvailability(!providerAvailable),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: providerAvailable
                        ? AppTheme.successSoft
                        : AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: providerAvailable
                          ? AppTheme.success.withValues(alpha: 0.25)
                          : AppTheme.warningText.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: providerAvailable
                              ? AppTheme.success
                              : AppTheme.warningText,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        providerAvailable ? 'Online' : 'Busy',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: providerAvailable
                              ? AppTheme.success
                              : AppTheme.warningText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Search all listings',
            onPressed: () => context.go('/search'),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/provider/new'),
        icon: const Icon(Icons.add),
        label: const Text('List vehicle'),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 0),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Service type pills
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: const Text('All services'),
                          selected: listingType == null,
                          onSelected: loading
                              ? null
                              : (_) {
                                  setState(() => listingType = null);
                                  load();
                                },
                        ),
                      ),
                      ...VehicleCategoryMeta.listingTypeShort.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.value),
                            selected: listingType == entry.key,
                            onSelected: loading
                                ? null
                                : (selected) {
                                    setState(() => listingType =
                                        selected ? entry.key : null);
                                    load();
                                  },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                // Vehicle categories horizontal rail
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: const Icon(Icons.apps_rounded, size: 16),
                          label: const Text('All vehicles'),
                          selected: category == null,
                          showCheckmark: false,
                          onSelected: loading
                              ? null
                              : (_) {
                                  setState(() => category = null);
                                  load();
                                },
                        ),
                      ),
                      ...VehicleCategoryMeta.categories.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: Icon(
                              VehicleCategoryMeta.iconForSlug(entry.key),
                              size: 16,
                            ),
                            label: Text(entry.value),
                            selected: category == entry.key,
                            showCheckmark: false,
                            onSelected: loading
                                ? null
                                : (selected) {
                                    setState(() =>
                                        category = selected ? entry.key : null);
                                    load();
                                  },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: loading ? null : openRadiusSheet,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.radar,
                                size: 15,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Within ${radius.round()} km',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.keyboard_arrow_down,
                                size: 16,
                                color: AppTheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (!loading && errorMessage == null)
                        Text(
                          '${items.length} ${items.length == 1 ? 'listing' : 'listings'}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      const Spacer(),
                      if (hasActiveFilters)
                        TextButton(
                          onPressed: loading ? null : resetFilters,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  if (message != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.warningBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.warningText.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_off_outlined,
                            size: 18,
                            color: AppTheme.warningText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              message!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.warningText,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: loading ? null : load,
                            child: const Text('Retry GPS'),
                          ),
                        ],
                      ),
                    ),
                  if (loading)
                    const ListingSkeletonList()
                  else if (errorMessage != null)
                    ErrorStateView(message: errorMessage!, onRetry: load)
                  else if (items.isEmpty)
                    EmptyStateView(
                      icon: Icons.directions_car_outlined,
                      title: 'No vehicles found nearby',
                      subtitle:
                          'Try expanding your search radius beyond ${radius.round()} km or clearing filters.',
                      actionLabel:
                          radius < 50 ? 'Expand to 50 km' : 'Reset filters',
                      onAction: () {
                        if (radius < 50) {
                          setState(() => radius = 50);
                          load();
                        } else {
                          resetFilters();
                        }
                      },
                    )
                  else
                    ...items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ListingCard(listing: item),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
