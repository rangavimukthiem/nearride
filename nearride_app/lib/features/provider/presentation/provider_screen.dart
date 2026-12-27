import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/state_views.dart';

class ProviderScreen extends ConsumerStatefulWidget {
  const ProviderScreen({super.key});

  @override
  ConsumerState<ProviderScreen> createState() => _ProviderScreenState();
}

class _ProviderScreenState extends ConsumerState<ProviderScreen> {
  bool loading = true;
  String? error;
  bool profileComplete = false;
  bool isAvailable = true;
  bool updatingAvailability = false;
  Map<String, dynamic> stats = const {};
  List<Map<String, dynamic>> listings = const [];
  String? busyId;

  @override
  void initState() {
    super.initState();
    load();
  }

  String _messageFor(Object exception) {
    if (exception is DioException) {
      final data = exception.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
    }
    return 'Could not load your provider dashboard.';
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final dio = ref.read(apiProvider).dio;
      final profileRes = await dio.get('/provider/profile');
      final profileData = profileRes.data['data'];
      final complete = profileData is Map &&
          (profileData['completedProfile'] == true ||
              profileData['completedProfile'] == 1);
      final available = profileData is Map &&
          (profileData['isAvailable'] == true ||
              profileData['isAvailable'] == 1);

      final listingsRes = await dio.get('/provider/listings');
      final statsRes = await dio.get('/provider/statistics');

      if (mounted) {
        setState(() {
          profileComplete = complete;
          isAvailable = available;
          listings = (listingsRes.data['data'] as List? ?? const [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(growable: false);
          stats = statsRes.data['data'] is Map
              ? Map<String, dynamic>.from(statsRes.data['data'] as Map)
              : const {};
        });
      }
    } on DioException catch (exception) {
      if (exception.response?.statusCode == 401) {
        if (mounted) context.go('/login?redirect=%2Fprovider');
        return;
      }
      if (mounted) setState(() => error = _messageFor(exception));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> toggleAvailability(bool value) async {
    setState(() => updatingAvailability = true);
    try {
      final response = await ref.read(apiProvider).dio.patch(
        '/provider/availability',
        data: {'isAvailable': value},
      );
      if (mounted) {
        setState(() => isAvailable = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] as String)),
        );
        await load();
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_messageFor(exception))),
        );
      }
    } finally {
      if (mounted) setState(() => updatingAvailability = false);
    }
  }

  Future<void> toggleListingStatus(Map<String, dynamic> listing) async {
    final publicId = listing['publicId'] as String;
    final current = listing['status'] as String? ?? 'active';
    final next = current == 'active' ? 'paused' : 'active';
    setState(() => busyId = publicId);
    try {
      final response = await ref.read(apiProvider).dio.patch(
        '/provider/listings/$publicId/status',
        data: {'status': next},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] as String)),
        );
        await load();
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_messageFor(exception))),
        );
      }
    } finally {
      if (mounted) setState(() => busyId = null);
    }
  }

  Future<void> deleteListing(Map<String, dynamic> listing) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete listing?'),
        content: Text(
          '“${listing['title']}” will be permanently removed from NearRide.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final publicId = listing['publicId'] as String;
    setState(() => busyId = publicId);
    try {
      final response =
          await ref.read(apiProvider).dio.delete('/provider/listings/$publicId');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] as String)),
        );
        await load();
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_messageFor(exception))),
        );
      }
    } finally {
      if (mounted) setState(() => busyId = null);
    }
  }

  Future<void> openCreateListing() async {
    final created = await context.push<bool>('/provider/new');
    if (created == true && mounted) await load();
  }

  int _intStat(String key) {
    final value = stats[key];
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Provider Hub'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        onPressed: openCreateListing,
        icon: const Icon(Icons.add),
        label: const Text('New listing'),
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? ErrorStateView(message: error!, onRetry: load)
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                    children: [
                      if (!profileComplete)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.warningText.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: AppTheme.warningText,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Complete your provider profile & contacts before publishing a listing.',
                                  style: TextStyle(
                                    color: AppTheme.warningText,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => context.push('/profile'),
                                child: const Text('Profile'),
                              ),
                            ],
                          ),
                        ),
                      if (profileComplete)
                        Card(
                          margin: const EdgeInsets.only(bottom: 14),
                          child: SwitchListTile(
                            value: isAvailable,
                            onChanged: updatingAvailability
                                ? null
                                : toggleAvailability,
                            secondary: CircleAvatar(
                              backgroundColor: isAvailable
                                  ? AppTheme.successSoft
                                  : AppTheme.warningBg,
                              child: Icon(
                                isAvailable
                                    ? Icons.check_circle_outline
                                    : Icons.pause_circle_outline,
                                color: isAvailable
                                    ? AppTheme.success
                                    : AppTheme.warningText,
                              ),
                            ),
                            title: Text(
                              isAvailable
                                  ? 'Available for hires'
                                  : 'Currently marked busy',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              isAvailable
                                  ? 'Your active listings are visible in nearby searches.'
                                  : 'Your listings are temporarily hidden from searches.',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                      // Metrics row
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'Active',
                              value: '${_intStat('activeListings')}',
                              icon: Icons.directions_car_outlined,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'Pending',
                              value: '${_intStat('pendingListings')}',
                              icon: Icons.hourglass_bottom_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'Views',
                              value: '${_intStat('totalViews')}',
                              icon: Icons.visibility_outlined,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'Contacts',
                              value: '${_intStat('totalContactClicks')}',
                              icon: Icons.call_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Text(
                            'Your listings',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          Text(
                            '${listings.length} total',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.mutedInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (listings.isEmpty)
                        EmptyStateView(
                          icon: Icons.add_road_outlined,
                          title: 'No listings published yet',
                          subtitle:
                              'List your car, van, bike, lorry, or driving service so nearby riders can contact you directly.',
                          actionLabel: 'Create first listing',
                          onAction: openCreateListing,
                        )
                      else
                        ...listings.map(
                          (listing) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ProviderListingCard(
                              listing: listing,
                              busy: busyId == listing['publicId'],
                              onTap: listing['status'] == 'active'
                                  ? () => context
                                      .push('/listing/${listing['publicId']}')
                                  : null,
                              onToggleStatus: (listing['status'] == 'active' ||
                                      listing['status'] == 'paused')
                                  ? () => toggleListingStatus(listing)
                                  : null,
                              onDelete: () => deleteListing(listing),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Icon(icon, size: 18, color: AppTheme.primary),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderListingCard extends StatelessWidget {
  const _ProviderListingCard({
    required this.listing,
    required this.busy,
    required this.onDelete,
    this.onTap,
    this.onToggleStatus,
  });

  final Map<String, dynamic> listing;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onToggleStatus;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final status = listing['status'] as String? ?? 'pending';
    final thumbnail = listing['thumbnailUrl'] as String?;
    final views = listing['viewCount'] ?? 0;
    final clicks = listing['contactClickCount'] ?? 0;
    final type = listing['listingType'] as String? ?? '';
    final typeLabel = VehicleCategoryMeta.listingTypeShort[type] ?? type;

    final (bgColor, fgColor, statusText) = switch (status) {
      'active' => (AppTheme.successSoft, AppTheme.success, 'Active'),
      'paused' => (AppTheme.warningBg, AppTheme.warningText, 'Paused'),
      'rejected' => (
          Theme.of(context).colorScheme.errorContainer,
          Theme.of(context).colorScheme.onErrorContainer,
          'Rejected',
        ),
      _ => (AppTheme.primarySoft, AppTheme.primary, 'Pending review'),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 78,
                      height: 78,
                      child: thumbnail == null
                          ? Container(
                              color: AppTheme.primarySoft,
                              child: const Icon(
                                Icons.directions_car_outlined,
                                color: AppTheme.primary,
                              ),
                            )
                          : CachedNetworkImage(
                              imageUrl: thumbnail,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                color: AppTheme.primarySoft,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                listing['title'] as String? ?? 'Listing',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            StatusPill(
                              label: statusText,
                              backgroundColor: bgColor,
                              foregroundColor: fgColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          typeLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.visibility_outlined,
                                size: 14, color: AppTheme.mutedInk),
                            const SizedBox(width: 4),
                            Text(
                              '$views views',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Icon(Icons.call_outlined,
                                size: 14, color: AppTheme.mutedInk),
                            const SizedBox(width: 4),
                            Text(
                              '$clicks contacts',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              if (busy)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: LinearProgressIndicator(),
                )
              else
                Row(
                  children: [
                    if (onToggleStatus != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onToggleStatus,
                          icon: Icon(
                            status == 'active'
                                ? Icons.pause_outlined
                                : Icons.play_arrow_outlined,
                            size: 18,
                          ),
                          label: Text(status == 'active' ? 'Pause' : 'Resume'),
                        ),
                      ),
                    if (onToggleStatus != null) const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
