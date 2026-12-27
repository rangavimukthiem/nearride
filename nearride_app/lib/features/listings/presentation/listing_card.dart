import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/token_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/vehicle_listing.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/state_views.dart';

class ListingCard extends ConsumerStatefulWidget {
  const ListingCard({
    super.key,
    required this.listing,
    this.initiallySaved = false,
    this.onRemoved,
  });

  final VehicleListing listing;
  final bool initiallySaved;
  final VoidCallback? onRemoved;

  @override
  ConsumerState<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends ConsumerState<ListingCard> {
  late bool saved = widget.initiallySaved;
  bool saving = false;

  Future<void> toggleFavourite() async {
    final token = await const TokenStore().access();
    if (token == null || token.isEmpty) {
      if (mounted) context.push('/login');
      return;
    }
    setState(() => saving = true);
    try {
      final repository = ref.read(listingRepositoryProvider);
      if (saved) {
        await repository.removeFavourite(widget.listing.publicId);
      } else {
        await repository.saveFavourite(widget.listing.publicId);
      }
      if (mounted) {
        setState(() => saved = !saved);
        if (!saved) widget.onRemoved?.call();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(saved
                  ? 'Saved to your favourites.'
                  : 'Removed from favourites.'),
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update favourites.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final typeLabel =
        VehicleCategoryMeta.listingTypeShort[listing.listingType] ??
            listing.typeLabel;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          final distance = listing.distanceKm;
          final location = Uri(
            path: '/listing/${listing.publicId}',
            queryParameters:
                distance == null ? null : {'distanceKm': '$distance'},
          ).toString();
          context.push(location);
        },
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Hero(
                    tag: 'listing-image-${listing.publicId}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 102,
                        height: 112,
                        child: listing.thumbnailUrl == null
                            ? Container(
                                color: AppTheme.primarySoft,
                                child: const Icon(
                                  Icons.directions_car_outlined,
                                  size: 38,
                                  color: AppTheme.primary,
                                ),
                              )
                            : CachedNetworkImage(
                                imageUrl: listing.thumbnailUrl!,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(
                                  color: const Color(0xFFEAEFED),
                                ),
                                errorWidget: (_, __, ___) => Container(
                                  color: AppTheme.primarySoft,
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (listing.listingVerified)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified,
                              size: 12,
                              color: AppTheme.primary,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Verified',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            listing.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: saving ? null : toggleFavourite,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                saved ? Icons.favorite : Icons.favorite_border,
                                key: ValueKey(saved),
                                size: 21,
                                color: saved
                                    ? Theme.of(context).colorScheme.error
                                    : AppTheme.mutedInk,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Text(
                            typeLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        if (listing.hasAirConditioning)
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.ac_unit,
                                  size: 12, color: AppTheme.primary),
                              SizedBox(width: 2),
                              Text(
                                'AC',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                        if (listing.vehicleLabel != null)
                          Text(
                            listing.vehicleLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.mutedInk),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppTheme.mutedInk,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            [listing.publicAreaName, listing.distanceLabel]
                                .whereType<String>()
                                .join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.mutedInk),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 14,
                          color: AppTheme.mutedInk,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            listing.providerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.mutedInk),
                          ),
                        ),
                        if (listing.providerVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified,
                            size: 14,
                            color: AppTheme.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        StatusPill(
                          label: listing.availableNow ? 'Available' : 'Ask',
                          backgroundColor: listing.availableNow
                              ? AppTheme.successSoft
                              : AppTheme.warningBg,
                          foregroundColor: listing.availableNow
                              ? AppTheme.success
                              : AppTheme.warningText,
                          dotColor: listing.availableNow
                              ? AppTheme.success
                              : AppTheme.warningText,
                        ),
                        const Spacer(),
                        if (listing.priceLabel != null)
                          Text(
                            listing.priceLabel!,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryDark,
                                ),
                          ),
                      ],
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
