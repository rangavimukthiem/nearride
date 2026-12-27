import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

abstract final class VehicleCategoryMeta {
  static const categories = <String, String>{
    'motorbike': 'Motorbike',
    'three-wheeler': 'Three Wheeler',
    'car': 'Car',
    'suv': 'SUV',
    'van': 'Van',
    'bus': 'Bus',
    'pickup': 'Pickup',
    'lorry': 'Lorry',
    'tow-vehicle': 'Tow Vehicle',
    'tractor': 'Tractor',
    'other': 'Other',
  };

  static const listingTypes = <String, String>{
    'vehicle_with_driver': 'Hire (with driver)',
    'vehicle_without_driver': 'Self-drive rental',
    'driver_only': 'Driver only',
  };

  static const listingTypeShort = <String, String>{
    'vehicle_with_driver': 'With Driver',
    'vehicle_without_driver': 'Rental',
    'driver_only': 'Driver Only',
  };

  static IconData iconForSlug(String? slug) {
    switch (slug) {
      case 'motorbike':
        return Icons.two_wheeler;
      case 'three-wheeler':
        return Icons.electric_rickshaw;
      case 'car':
        return Icons.directions_car_outlined;
      case 'suv':
        return Icons.directions_car_filled_outlined;
      case 'van':
        return Icons.airport_shuttle_outlined;
      case 'bus':
        return Icons.directions_bus_outlined;
      case 'pickup':
        return Icons.local_shipping_outlined;
      case 'lorry':
        return Icons.fire_truck_outlined;
      case 'tow-vehicle':
        return Icons.car_repair_outlined;
      case 'tractor':
        return Icons.agriculture_outlined;
      default:
        return Icons.commute_outlined;
    }
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.dotColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppTheme.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppTheme.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.mutedInk,
                    height: 1.4,
                  ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorStateView extends StatelessWidget {
  const ErrorStateView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      icon: Icons.wifi_off_rounded,
      title: 'Something went wrong',
      subtitle: message,
      actionLabel: 'Try again',
      onAction: onRetry,
    );
  }
}

class ListingSkeletonList extends StatelessWidget {
  const ListingSkeletonList({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (index) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 98,
                  height: 108,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAEFED),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bar(double.infinity, 16),
                      const SizedBox(height: 8),
                      _bar(140, 12),
                      const SizedBox(height: 10),
                      _bar(180, 12),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _bar(86, 20),
                          _bar(72, 18),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(double width, double height) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFEAEFED),
          borderRadius: BorderRadius.circular(8),
        ),
      );
}
