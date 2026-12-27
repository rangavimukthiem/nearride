import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/vehicle_listing.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import '../../../shared/widgets/state_views.dart';
import '../../listings/presentation/listing_card.dart';

class FavouritesScreen extends ConsumerStatefulWidget {
  const FavouritesScreen({super.key});

  @override
  ConsumerState<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends ConsumerState<FavouritesScreen> {
  List<VehicleListing> items = const [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final result = await ref.read(listingRepositoryProvider).favourites();
      if (mounted) setState(() => items = result);
    } on DioException catch (exception) {
      if (exception.response?.statusCode == 401) {
        if (mounted) context.go('/login?redirect=%2Ffavourites');
        return;
      }
      if (mounted) {
        setState(() => error = 'Could not load your saved listings.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void remove(VehicleListing listing) {
    setState(() => items = items
        .where((item) => item.publicId != listing.publicId)
        .toList(growable: false));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Saved listings')),
        bottomNavigationBar: const AppBottomNav(currentIndex: 2),
        body: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              if (loading)
                const ListingSkeletonList(count: 3)
              else if (error != null)
                ErrorStateView(message: error!, onRetry: load)
              else if (items.isEmpty)
                EmptyStateView(
                  icon: Icons.favorite_border_rounded,
                  title: 'No saved vehicles yet',
                  subtitle:
                      'Tap the heart icon on any listing to save it here for quick access later.',
                  actionLabel: 'Explore nearby rides',
                  onAction: () => context.go('/'),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${items.length} saved ${items.length == 1 ? 'listing' : 'listings'}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ),
                ...items.map(
                  (listing) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ListingCard(
                      listing: listing,
                      initiallySaved: true,
                      onRemoved: () => remove(listing),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}
