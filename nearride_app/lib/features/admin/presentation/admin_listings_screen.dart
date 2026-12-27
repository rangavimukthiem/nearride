import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/state_views.dart';

class AdminListingsScreen extends ConsumerStatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  ConsumerState<AdminListingsScreen> createState() =>
      _AdminListingsScreenState();
}

class _AdminListingsScreenState extends ConsumerState<AdminListingsScreen> {
  List<Map<String, dynamic>> listings = const [];
  bool loading = true;
  String? error;
  String? processingId;
  String statusFilter = 'pending';

  static const _quickRejectReasons = [
    'Blurry or unclear vehicle photos',
    'Incomplete vehicle or licence details',
    'Duplicate listing',
    'Invalid contact details',
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  String messageFor(Object exception) {
    if (exception is DioException) {
      final data = exception.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
    }
    return 'Could not load the moderation queue.';
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final response = await ref.read(apiProvider).dio.get(
        '/admin/listings',
        queryParameters: {'status': statusFilter},
      );
      final data = response.data['data'] as List? ?? const [];
      if (mounted) {
        setState(() {
          listings = data
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(growable: false);
        });
      }
    } on DioException catch (exception) {
      if (exception.response?.statusCode == 401) {
        if (mounted) context.go('/login?redirect=%2Fadmin%2Flistings');
        return;
      }
      if (mounted) setState(() => error = messageFor(exception));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> moderate(
    Map<String, dynamic> listing,
    String status, {
    String? note,
  }) async {
    final publicId = listing['publicId'] as String;
    setState(() {
      processingId = publicId;
      error = null;
    });
    try {
      final response = await ref.read(apiProvider).dio.patch(
        '/admin/listings/$publicId/moderation',
        data: {'status': status, 'moderationNote': note},
      );
      if (mounted) {
        setState(() => listings = listings
            .where((item) => item['publicId'] != publicId)
            .toList(growable: false));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] as String)),
        );
      }
    } catch (exception) {
      if (mounted) setState(() => error = messageFor(exception));
    } finally {
      if (mounted) setState(() => processingId = null);
    }
  }

  Future<void> approve(Map<String, dynamic> listing) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve listing?'),
        content: Text(
          '“${listing['title']}” will become visible in public feeds.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await moderate(listing, 'active');
  }

  Future<void> reject(Map<String, dynamic> listing) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject listing'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickRejectReasons
                    .map(
                      (reason) => ActionChip(
                        label: Text(reason, style: const TextStyle(fontSize: 12)),
                        onPressed: () => controller.text = reason,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason *',
                  hintText: 'Explain what the provider needs to correct',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null && mounted) {
      await moderate(listing, 'rejected', note: note);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Listing moderation'),
          actions: [
            IconButton(
              onPressed: loading ? null : load,
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  for (final entry in const [
                    ('pending', 'Pending'),
                    ('active', 'Approved'),
                    ('rejected', 'Rejected'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.$2),
                        selected: statusFilter == entry.$1,
                        onSelected: loading
                            ? null
                            : (_) {
                                setState(() => statusFilter = entry.$1);
                                load();
                              },
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (error != null)
                      ErrorStateView(message: error!, onRetry: load)
                    else if (loading)
                      const ListingSkeletonList(count: 3)
                    else if (listings.isEmpty)
                      EmptyStateView(
                        icon: Icons.fact_check_outlined,
                        title: 'Queue is clear',
                        subtitle: 'No $statusFilter listings right now.',
                      )
                    else
                      ...listings.map(
                        (listing) => Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _ModerationCard(
                            listing: listing,
                            processing: processingId == listing['publicId'],
                            canModerate: statusFilter == 'pending',
                            onApprove: () => approve(listing),
                            onReject: () => reject(listing),
                          ),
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

class _ModerationCard extends StatelessWidget {
  const _ModerationCard({
    required this.listing,
    required this.processing,
    required this.canModerate,
    required this.onApprove,
    required this.onReject,
  });

  final Map<String, dynamic> listing;
  final bool processing;
  final bool canModerate;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final thumbnail = listing['thumbnailUrl'] as String?;
    final rawImageCount = listing['imageCount'];
    final imageCount = rawImageCount is num
        ? rawImageCount.toInt()
        : int.tryParse('$rawImageCount') ?? 0;
    final status = listing['status'] as String? ?? 'pending';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 170,
                width: double.infinity,
                child: thumbnail == null
                    ? Container(
                        color: AppTheme.primarySoft,
                        child: const Icon(
                          Icons.directions_car_outlined,
                          size: 58,
                          color: AppTheme.primary,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: thumbnail,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            const Icon(Icons.broken_image_outlined, size: 48),
                      ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: StatusPill(
                  label: '$imageCount photos',
                  backgroundColor: Colors.black.withValues(alpha: 0.7),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        listing['title'] as String? ?? 'Untitled listing',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    StatusPill(
                      label: status.toUpperCase(),
                      backgroundColor: status == 'active'
                          ? AppTheme.successSoft
                          : status == 'rejected'
                              ? Theme.of(context).colorScheme.errorContainer
                              : AppTheme.warningBg,
                      foregroundColor: status == 'active'
                          ? AppTheme.success
                          : status == 'rejected'
                              ? Theme.of(context).colorScheme.onErrorContainer
                              : AppTheme.warningText,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  VehicleCategoryMeta.listingTypeShort[listing['listingType']] ??
                      '${listing['listingType']}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.mutedInk,
                  ),
                ),
                const SizedBox(height: 10),
                Text(listing['description'] as String? ?? 'No description'),
                const Divider(height: 22),
                Text(
                  'Provider: ${listing['providerName']} (${listing['providerEmail']})',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  'Area: ${listing['publicAreaName'] ?? 'Not provided'}',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  'Vehicle: ${listing['manufacturer'] ?? '-'} ${listing['model'] ?? '-'} • ${listing['registrationNumberMasked'] ?? '-'}',
                  style: const TextStyle(fontSize: 13),
                ),
                if (listing['moderationNote'] != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Note: ${listing['moderationNote']}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (canModerate) ...[
                  const SizedBox(height: 14),
                  if (processing)
                    const Center(child: CircularProgressIndicator())
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onReject,
                            icon: const Icon(Icons.close),
                            label: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onApprove,
                            icon: const Icon(Icons.check),
                            label: const Text('Approve'),
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
