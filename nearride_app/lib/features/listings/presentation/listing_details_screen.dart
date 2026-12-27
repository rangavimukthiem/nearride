import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ads/admob_banner.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/token_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/vehicle_listing.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/state_views.dart';

class ListingDetailsScreen extends ConsumerStatefulWidget {
  const ListingDetailsScreen({
    super.key,
    required this.id,
    this.distanceKm,
  });

  final String id;
  final double? distanceKm;

  @override
  ConsumerState<ListingDetailsScreen> createState() =>
      _ListingDetailsScreenState();
}

class _ListingDetailsScreenState extends ConsumerState<ListingDetailsScreen> {
  final PageController _pageController = PageController();
  VehicleListing? _listing;
  bool _loading = true;
  String? _error;
  int _currentPage = 0;
  bool _saved = false;
  bool _savingFav = false;

  static const _reportReasons = <String, String>{
    'incorrect_information': 'Incorrect information',
    'unavailable': 'No longer available',
    'fraud': 'Suspected scam or fraud',
    'unsafe_vehicle': 'Unsafe vehicle or conduct',
    'duplicate': 'Duplicate listing',
    'offensive_content': 'Offensive content',
    'other': 'Other reason',
  };

  @override
  void initState() {
    super.initState();
    _load();
    _checkSaved();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final item = await ref.read(listingRepositoryProvider).detail(widget.id);
      if (mounted) setState(() => _listing = item);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load this listing.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkSaved() async {
    final token = await const TokenStore().access();
    if (token == null || token.isEmpty) return;
    try {
      final favs = await ref.read(listingRepositoryProvider).favourites();
      if (mounted) {
        setState(() {
          _saved = favs.any((item) => item.publicId == widget.id);
        });
      }
    } catch (_) {
      // Non-critical check.
    }
  }

  Future<void> _toggleFavourite() async {
    final token = await const TokenStore().access();
    if (token == null || token.isEmpty) {
      if (mounted) {
        context.push('/login?redirect=${Uri.encodeComponent('/listing/${widget.id}')}');
      }
      return;
    }
    setState(() => _savingFav = true);
    try {
      final repo = ref.read(listingRepositoryProvider);
      if (_saved) {
        await repo.removeFavourite(widget.id);
      } else {
        await repo.saveFavourite(widget.id);
      }
      if (mounted) {
        setState(() => _saved = !_saved);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(_saved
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
      if (mounted) setState(() => _savingFav = false);
    }
  }

  String _distanceLabel(double distance) => distance < 1
      ? '${(distance * 1000).round()} m away'
      : '${distance.toStringAsFixed(1)} km away';

  String _normalized(String value) {
    var number = value.replaceAll(RegExp(r'[^0-9+]'), '');
    if (number.startsWith('0')) number = '+94${number.substring(1)}';
    return number;
  }

  Future<void> _contact(VehicleListing listing, bool whatsapp) async {
    ref
        .read(listingRepositoryProvider)
        .event(listing.publicId, whatsapp ? 'whatsapp_click' : 'phone_click');
    final number = _normalized(
        whatsapp ? listing.whatsappNumber ?? listing.phone : listing.phone);
    final uri = whatsapp
        ? Uri.parse(
            'https://wa.me/${number.replaceFirst('+', '')}?text=${Uri.encodeComponent('Hello, I found your vehicle listing "${listing.title}" on NearRide. Is it currently available?')}')
        : Uri.parse('tel:$number');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openReportSheet(VehicleListing listing) async {
    final token = await const TokenStore().access();
    if (token == null || token.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to report a listing.')),
        );
        context.push('/login?redirect=${Uri.encodeComponent('/listing/${listing.publicId}')}');
      }
      return;
    }

    if (!mounted) return;
    String selectedReason = _reportReasons.keys.first;
    final noteController = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Report listing',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Help keep NearRide trustworthy. Select the issue you noticed.',
                  style: TextStyle(color: AppTheme.mutedInk),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _reportReasons.entries
                      .map(
                        (entry) => ChoiceChip(
                          label: Text(entry.value),
                          selected: selectedReason == entry.key,
                          onSelected: submitting
                              ? null
                              : (_) => setModalState(
                                    () => selectedReason = entry.key,
                                  ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  maxLength: 500,
                  enabled: !submitting,
                  decoration: const InputDecoration(
                    labelText: 'Additional details (optional)',
                    hintText: 'Share any helpful context for reviewers…',
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() => submitting = true);
                            try {
                              await ref
                                  .read(listingRepositoryProvider)
                                  .report(
                                    listing.publicId,
                                    reason: selectedReason,
                                    description: noteController.text,
                                  );
                              if (sheetContext.mounted) {
                                Navigator.of(sheetContext).pop();
                              }
                              if (mounted) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Thank you. Your report has been submitted for review.',
                                    ),
                                  ),
                                );
                              }
                            } on DioException catch (e) {
                              if (mounted) {
                                final msg = e.response?.data is Map &&
                                        e.response!.data['message'] is String
                                    ? e.response!.data['message'] as String
                                    : 'Could not submit report. Please try again.';
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(content: Text(msg)),
                                );
                              }
                            } finally {
                              if (sheetContext.mounted) {
                                setModalState(() => submitting = false);
                              }
                            }
                          },
                    child: Text(
                      submitting ? 'Submitting report…' : 'Submit report',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    noteController.dispose();
  }

  void _openFullScreenGallery(List<String> images, int initialIndex) {
    if (images.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullScreenGallery(
          images: images,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppTheme.primary),
            const SizedBox(width: 10),
            SizedBox(
              width: 108,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.mutedInk,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) =>
      Card(
        margin: const EdgeInsets.only(top: 14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: AppTheme.primary),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                  ),
                ],
              ),
              const Divider(height: 22),
              ...children,
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final listing = _listing;

    return Scaffold(
      appBar: AppBar(
        title: Text(listing?.categoryName ?? 'Listing details'),
        actions: [
          if (listing != null) ...[
            IconButton(
              tooltip: _saved ? 'Remove from saved' : 'Save listing',
              onPressed: _savingFav ? null : _toggleFavourite,
              icon: Icon(
                _saved ? Icons.favorite : Icons.favorite_border,
                color: _saved ? Theme.of(context).colorScheme.error : null,
              ),
            ),
            IconButton(
              tooltip: 'Report listing',
              onPressed: () => _openReportSheet(listing),
              icon: const Icon(Icons.flag_outlined),
            ),
          ],
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (listing != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.cardBorder)),
              ),
              child: SafeArea(
                top: false,
                bottom: false,
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _contact(listing, false),
                        icon: const Icon(Icons.call),
                        label: const Text('Call provider'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          backgroundColor: AppTheme.primarySoft,
                          side: BorderSide(
                            color: AppTheme.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        onPressed: () => _contact(listing, true),
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const AdMobBanner(),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || listing == null
              ? ErrorStateView(
                  message: _error ?? 'Could not load this listing.',
                  onRetry: _load,
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    // Photo gallery
                    SizedBox(
                      height: 250,
                      child: listing.images.isEmpty
                          ? Hero(
                              tag: 'listing-image-${listing.publicId}',
                              child: Container(
                                color: AppTheme.primarySoft,
                                child: const Center(
                                  child: Icon(
                                    Icons.directions_car_outlined,
                                    size: 84,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                            )
                          : Stack(
                              children: [
                                PageView.builder(
                                  controller: _pageController,
                                  itemCount: listing.images.length,
                                  onPageChanged: (index) =>
                                      setState(() => _currentPage = index),
                                  itemBuilder: (context, index) {
                                    final imageWidget = CachedNetworkImage(
                                      imageUrl: listing.images[index],
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      placeholder: (_, __) => Container(
                                        color: const Color(0xFFEAEFED),
                                      ),
                                      errorWidget: (_, __, ___) => Container(
                                        color: AppTheme.primarySoft,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                          size: 54,
                                          color: AppTheme.mutedInk,
                                        ),
                                      ),
                                    );
                                    return GestureDetector(
                                      onTap: () => _openFullScreenGallery(
                                        listing.images,
                                        index,
                                      ),
                                      child: index == 0
                                          ? Hero(
                                              tag:
                                                  'listing-image-${listing.publicId}',
                                              child: imageWidget,
                                            )
                                          : imageWidget,
                                    );
                                  },
                                ),
                                Positioned(
                                  right: 14,
                                  bottom: 14,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${_currentPage + 1} / ${listing.images.length}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              StatusPill(
                                label: listing.availableNow
                                    ? 'Available now'
                                    : 'Ask availability',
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
                              if (listing.listingVerified)
                                const StatusPill(
                                  label: 'Verified listing',
                                  backgroundColor: AppTheme.primarySoft,
                                  foregroundColor: AppTheme.primary,
                                  icon: Icons.verified,
                                ),
                              if ((listing.distanceKm ?? widget.distanceKm) !=
                                  null)
                                StatusPill(
                                  label: _distanceLabel(
                                    listing.distanceKm ?? widget.distanceKm!,
                                  ),
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.ink,
                                  icon: Icons.near_me_outlined,
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            listing.title,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  [
                                    listing.typeLabel,
                                    if (listing.publicAreaName != null)
                                      listing.publicAreaName!,
                                  ].join(' • '),
                                  style: const TextStyle(
                                    color: AppTheme.mutedInk,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (listing.priceLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primarySoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    listing.priceLabel!,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryDark,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Quick highlights strip
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (listing.passengerCapacity != null)
                                _SpecChip(
                                  icon: Icons.airline_seat_recline_normal,
                                  label: '${listing.passengerCapacity} seats',
                                ),
                              _SpecChip(
                                icon: Icons.ac_unit,
                                label: listing.hasAirConditioning
                                    ? 'AC included'
                                    : 'Non-AC',
                              ),
                              if (listing.manufacturedYear != null)
                                _SpecChip(
                                  icon: Icons.calendar_today_outlined,
                                  label: '${listing.manufacturedYear}',
                                ),
                              if (listing.longDistanceAvailable)
                                const _SpecChip(
                                  icon: Icons.route_outlined,
                                  label: 'Long distance',
                                ),
                              if (listing.registrationNumber != null)
                                _SpecChip(
                                  icon: Icons.pin_outlined,
                                  label: listing.registrationNumber!,
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Provider summary card
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppTheme.primarySoft,
                                    backgroundImage:
                                        listing.providerAvatarUrl == null
                                            ? null
                                            : CachedNetworkImageProvider(
                                                listing.providerAvatarUrl!),
                                    child: listing.providerAvatarUrl == null
                                        ? Text(
                                            listing.providerName.isEmpty
                                                ? '?'
                                                : listing.providerName
                                                    .characters.first
                                                    .toUpperCase(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.primary,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                listing.providerName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                            if (listing.providerVerified) ...[
                                              const SizedBox(width: 5),
                                              const Icon(
                                                Icons.verified,
                                                size: 17,
                                                color: AppTheme.primary,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          listing.providerVerified
                                              ? 'Verified independent provider'
                                              : 'Independent provider',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppTheme.mutedInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'About this listing',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    listing.description ??
                                        'Contact the provider directly to confirm vehicle details, pricing, pickup location, timing, licensing, and availability.',
                                    style: const TextStyle(
                                      height: 1.5,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _section(
                            title: 'Vehicle Details',
                            icon: Icons.directions_car_outlined,
                            children: [
                              if (listing.vehicleLabel != null)
                                _infoRow(Icons.badge_outlined, 'Vehicle',
                                    listing.vehicleLabel!),
                              if (listing.categoryName != null)
                                _infoRow(Icons.category_outlined, 'Category',
                                    listing.categoryName!),
                              if (listing.manufacturedYear != null)
                                _infoRow(Icons.calendar_today_outlined, 'Year',
                                    '${listing.manufacturedYear}'),
                              if (listing.registrationNumber != null)
                                _infoRow(Icons.pin_outlined, 'Registration',
                                    listing.registrationNumber!),
                              if (listing.passengerCapacity != null)
                                _infoRow(
                                    Icons.airline_seat_recline_normal,
                                    'Capacity',
                                    '${listing.passengerCapacity} Seats'),
                              if (listing.loadCapacityKg != null)
                                _infoRow(Icons.scale_outlined, 'Load Capacity',
                                    '${listing.loadCapacityKg!.toStringAsFixed(0)} kg'),
                              _infoRow(
                                  Icons.ac_unit,
                                  'Air Conditioning',
                                  listing.hasAirConditioning
                                      ? 'Available'
                                      : 'Not Listed'),
                            ],
                          ),
                          _section(
                            title: 'Driver & Service',
                            icon: Icons.person_outline,
                            children: [
                              if (listing.listingVerified)
                                _infoRow(
                                  Icons.verified_outlined,
                                  'Listing',
                                  'Admin reviewed and verified',
                                ),
                              _infoRow(Icons.person_outline, 'Provider',
                                  listing.providerName),
                              if (listing.providerVerified)
                                _infoRow(
                                  Icons.verified_user_outlined,
                                  'Verification',
                                  'Verified Provider',
                                ),
                              _infoRow(Icons.work_outline, 'Service Type',
                                  listing.typeLabel),
                              _infoRow(
                                Icons.check_circle_outline,
                                'Availability',
                                listing.availableNow
                                    ? 'Available Now'
                                    : 'Currently Busy',
                              ),
                              _infoRow(
                                  Icons.route_outlined,
                                  'Long Distance',
                                  listing.longDistanceAvailable
                                      ? 'Available'
                                      : 'Not Listed'),
                              if (listing.emergencyContactAvailable)
                                _infoRow(Icons.emergency_outlined, 'Emergency',
                                    'Contact Available'),
                            ],
                          ),
                          _section(
                            title: 'Location & Pricing',
                            icon: Icons.payments_outlined,
                            children: [
                              if (listing.publicAreaName != null)
                                _infoRow(Icons.location_on_outlined, 'Area',
                                    listing.publicAreaName!),
                              if ((listing.distanceKm ?? widget.distanceKm) !=
                                  null)
                                _infoRow(
                                  Icons.near_me_outlined,
                                  'Distance',
                                  _distanceLabel(
                                    listing.distanceKm ?? widget.distanceKm!,
                                  ),
                                ),
                              if (listing.priceLabel != null)
                                _infoRow(Icons.payments_outlined,
                                    'Starting Price', listing.priceLabel!),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.warningText
                                    .withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 20,
                                  color: AppTheme.warningText,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Safety tip: Avoid advance bank transfers before verifying the provider, vehicle condition, and licence in person.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: AppTheme.warningText,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppConstants.disclaimer,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.mutedInk),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: TextButton.icon(
                              onPressed: () => _openReportSheet(listing),
                              icon: const Icon(Icons.flag_outlined, size: 18),
                              label: const Text('Report this listing'),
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

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _FullScreenGallery extends StatefulWidget {
  const _FullScreenGallery({
    required this.images,
    required this.initialIndex,
  });

  final List<String> images;
  final int initialIndex;

  @override
  State<_FullScreenGallery> createState() => _FullScreenGalleryState();
}

class _FullScreenGalleryState extends State<_FullScreenGallery> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} of ${widget.images.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.images.length,
        onPageChanged: (value) => setState(() => _index = value),
        itemBuilder: (context, index) => InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: Center(
            child: CachedNetworkImage(
              imageUrl: widget.images[index],
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}
