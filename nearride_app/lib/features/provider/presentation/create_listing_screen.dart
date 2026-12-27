import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/providers.dart';
import '../../../shared/widgets/state_views.dart';

class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key});

  @override
  ConsumerState<CreateListingScreen> createState() =>
      _CreateListingScreenState();
}

class _CreateListingScreenState extends ConsumerState<CreateListingScreen> {
  int step = 0;

  // Form Fields
  String type = 'vehicle_with_driver';
  int categoryId = 3; // Default Car
  final title = TextEditingController();
  final description = TextEditingController();
  final manufacturer = TextEditingController();
  final model = TextEditingController();
  final vehicleNumber = TextEditingController();
  final driverLicenseNumber = TextEditingController();
  final year = TextEditingController();
  final passengerCapacity = TextEditingController();
  final loadCapacity = TextEditingController();
  final startingPrice = TextEditingController();
  String priceUnit = 'negotiable';
  bool hasAirConditioning = true;
  bool longDistanceAvailable = true;
  final area = TextEditingController();
  String? profilePhone;
  String? profileWhatsapp;
  bool providerProfileComplete = false;
  bool loadingProfileContacts = true;

  double? lat;
  double? lng;
  bool fetchingLocation = false;
  String? locationStatus;

  List<XFile> selectedImages = [];
  XFile? driverPhoto;
  bool loading = false;
  String? error;

  static const _stepTitles = [
    'Service & Category',
    'Vehicle & Driver',
    'Pricing & Features',
    'Service Location',
    'Contacts & Photos',
  ];

  static const _categories = <(int, String, String)>[
    (1, 'motorbike', 'Motorbike'),
    (2, 'three-wheeler', 'Three Wheeler'),
    (3, 'car', 'Car'),
    (4, 'suv', 'SUV'),
    (5, 'van', 'Van'),
    (6, 'bus', 'Bus'),
    (7, 'pickup', 'Pickup'),
    (8, 'lorry', 'Lorry'),
    (9, 'tow-vehicle', 'Tow Vehicle'),
    (10, 'tractor', 'Tractor'),
    (11, 'other', 'Other'),
  ];

  @override
  void initState() {
    super.initState();
    loadProfileContacts();
    detectLocation();
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    manufacturer.dispose();
    model.dispose();
    vehicleNumber.dispose();
    driverLicenseNumber.dispose();
    year.dispose();
    passengerCapacity.dispose();
    loadCapacity.dispose();
    startingPrice.dispose();
    area.dispose();
    super.dispose();
  }

  bool get profileContactsValid =>
      RegExp(r'^07\d{8}$').hasMatch(profilePhone ?? '') &&
      RegExp(r'^07\d{8}$').hasMatch(profileWhatsapp ?? '');

  bool get hasDriver => type != 'vehicle_without_driver';
  bool get hasVehicle => type != 'driver_only';

  Future<void> loadProfileContacts() async {
    try {
      final response = await ref.read(apiProvider).dio.get('/auth/me');
      final providerResponse =
          await ref.read(apiProvider).dio.get('/provider/profile');
      final user = Map<String, dynamic>.from(response.data['data'] as Map);
      final provider = providerResponse.data['data'];
      if (mounted) {
        setState(() {
          profilePhone = user['phone'] as String?;
          profileWhatsapp = user['whatsappNumber'] as String?;
          providerProfileComplete = provider is Map &&
              (provider['completedProfile'] == true ||
                  provider['completedProfile'] == 1);
        });
      }
    } catch (exception) {
      if (exception is DioException && exception.response?.statusCode == 401) {
        if (mounted) context.go('/login?redirect=%2Fprovider%2Fnew');
        return;
      }
      if (mounted) setState(() => error = messageFor(exception));
    } finally {
      if (mounted) setState(() => loadingProfileContacts = false);
    }
  }

  Future<void> editProfileContacts() async {
    await context.push('/profile');
    if (mounted) {
      setState(() => loadingProfileContacts = true);
      await loadProfileContacts();
    }
  }

  Future<void> detectLocation() async {
    setState(() {
      fetchingLocation = true;
      locationStatus = null;
    });
    final result = await LocationService().current();
    if (mounted) {
      setState(() {
        fetchingLocation = false;
        if (result.position != null) {
          lat = result.position!.latitude;
          lng = result.position!.longitude;
          locationStatus = result.message ??
              'Location detected (${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)})';
        } else {
          locationStatus = result.message ?? 'Could not detect location.';
        }
      });
    }
  }

  Future<void> pickImages() async {
    final picker = ImagePicker();
    final images =
        await picker.pickMultiImage(imageQuality: 82, maxWidth: 1200);
    if (images.isNotEmpty) {
      setState(() {
        selectedImages = images.take(2).toList();
      });
    }
  }

  Future<void> pickDriverPhoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 900,
    );
    if (image != null && mounted) setState(() => driverPhoto = image);
  }

  String titleCase(String value) => value.trim().replaceAllMapped(
        RegExp(r"(^|[\s\-/])([a-zA-Z])"),
        (match) => '${match.group(1)}${match.group(2)!.toUpperCase()}',
      );

  String messageFor(Object exception) {
    if (exception is DioException) {
      final data = exception.response?.data;
      if (data is Map) {
        final errors = data['errors'];
        if (errors is List && errors.isNotEmpty) {
          return errors
              .whereType<Map>()
              .map((item) => item['message'])
              .whereType<String>()
              .join('\n');
        }
        if (data['message'] is String) return data['message'] as String;
      }
      if (exception.type == DioExceptionType.connectionError ||
          exception.type == DioExceptionType.connectionTimeout) {
        return 'Could not reach the NearRide server.';
      }
    }
    return 'Could not submit your listing. Complete your provider profile first.';
  }

  Future<void> submit() async {
    if (title.text.trim().isEmpty) {
      setState(() => error = 'Please enter a title for your listing.');
      return;
    }
    if (!profileContactsValid) {
      setState(
        () => error =
            'Update your mobile and WhatsApp numbers in your profile first.',
      );
      return;
    }
    if (!providerProfileComplete) {
      setState(
        () => error = 'Complete the provider section in your profile first.',
      );
      return;
    }
    if (lat == null || lng == null) {
      setState(
        () => error = 'Detect your GPS location before creating the listing.',
      );
      return;
    }
    if (hasVehicle && vehicleNumber.text.trim().isEmpty) {
      setState(() => error = 'Please enter the vehicle number.');
      return;
    }
    if (hasVehicle && selectedImages.length != 2) {
      setState(() => error = 'Please select exactly two vehicle photos.');
      return;
    }
    if (hasDriver && driverLicenseNumber.text.trim().isEmpty) {
      setState(() => error = 'Please enter the driver licence number.');
      return;
    }
    if (hasDriver && driverPhoto == null) {
      setState(() => error = 'Please select a clear driver photo.');
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final dio = ref.read(apiProvider).dio;

      if (driverPhoto != null) {
        final avatar = await MultipartFile.fromFile(
          driverPhoto!.path,
          filename: driverPhoto!.name,
        );
        await dio.post(
          '/auth/me/avatar',
          data: FormData.fromMap({'avatar': avatar}),
        );
      }

      final response = await dio.post(
        '/provider/listings',
        data: {
          'listingType': type,
          'categoryId': categoryId,
          'title': titleCase(title.text),
          'description': description.text.trim().isEmpty
              ? null
              : titleCase(description.text),
          'manufacturer': manufacturer.text.trim().isEmpty
              ? null
              : titleCase(manufacturer.text),
          'model': model.text.trim().isEmpty ? null : titleCase(model.text),
          'registrationNumber':
              hasVehicle ? vehicleNumber.text.trim().toUpperCase() : null,
          'driverLicenseNumber':
              hasDriver ? driverLicenseNumber.text.trim().toUpperCase() : null,
          'manufacturedYear': int.tryParse(year.text.trim()),
          'passengerCapacity': int.tryParse(passengerCapacity.text.trim()),
          'loadCapacityKg': double.tryParse(loadCapacity.text.trim()),
          'startingPrice': double.tryParse(startingPrice.text.trim()),
          'priceUnit': priceUnit,
          'hasAirConditioning': hasAirConditioning,
          'longDistanceAvailable': longDistanceAvailable,
          'latitude': lat!,
          'longitude': lng!,
          'publicAreaName':
              area.text.trim().isEmpty ? null : titleCase(area.text),
        },
      );

      final publicId = response.data['data']['publicId'] as String?;
      final createdStatus = response.data['data']['status'] as String?;

      if (publicId != null && selectedImages.isNotEmpty) {
        final formFiles = <MultipartFile>[];
        for (final img in selectedImages) {
          formFiles
              .add(await MultipartFile.fromFile(img.path, filename: img.name));
        }
        await dio.post(
          '/provider/listings/$publicId/images',
          data: FormData.fromMap({'images': formFiles}),
        );
      }

      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            icon: Icon(
              createdStatus == 'active'
                  ? Icons.check_circle_outline
                  : Icons.hourglass_top_rounded,
              color: AppTheme.primary,
              size: 40,
            ),
            title: Text(
              createdStatus == 'active'
                  ? 'Listing Published'
                  : 'Listing Pending Review',
            ),
            content: Text(
              createdStatus == 'active'
                  ? 'Your listing is active and can now appear in nearby feeds.'
                  : 'Your listing was saved successfully and will appear in public feeds once reviewed.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  context.pop(true);
                },
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (exception) {
      if (exception is DioException && exception.response?.statusCode == 401) {
        if (mounted) context.go('/login?redirect=%2Fprovider%2Fnew');
        return;
      }
      if (mounted) setState(() => error = messageFor(exception));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void nextStep() {
    if (step == 1 && title.text.trim().isEmpty) {
      setState(() => error = 'Please enter a title for your listing.');
      return;
    }
    if (step == 1 && hasVehicle && vehicleNumber.text.trim().isEmpty) {
      setState(() => error = 'Please enter the vehicle number.');
      return;
    }
    if (step == 1 && hasDriver && driverLicenseNumber.text.trim().isEmpty) {
      setState(() => error = 'Please enter the driver licence number.');
      return;
    }
    if (step == 3 && (lat == null || lng == null)) {
      setState(
        () => error = 'Detect your GPS location before continuing.',
      );
      return;
    }
    if (step == 4 && !profileContactsValid) {
      setState(
        () => error =
            'Update your mobile and WhatsApp numbers in your profile first.',
      );
      return;
    }
    if (step == 4 && !providerProfileComplete) {
      setState(
        () => error = 'Complete the provider section in your profile first.',
      );
      return;
    }
    if (step == 4 && hasVehicle && selectedImages.length != 2) {
      setState(() => error = 'Please select exactly two vehicle photos.');
      return;
    }
    if (step == 4 && hasDriver && driverPhoto == null) {
      setState(() => error = 'Please select a clear driver photo.');
      return;
    }
    setState(() {
      error = null;
      if (step < 4) {
        step++;
      } else {
        submit();
      }
    });
  }

  Future<void> cancelCreation() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.exit_to_app_outlined),
        title: const Text('Discard listing?'),
        content: const Text(
          'Your listing has not been submitted yet. Any entered details will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Listing'),
        leading: IconButton(
          tooltip: 'Close',
          onPressed: loading ? null : cancelCreation,
          icon: const Icon(Icons.close),
        ),
      ),
      bottomNavigationBar: loading
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.cardBorder)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    if (step > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            error = null;
                            step--;
                          }),
                          child: const Text('Back'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: nextStep,
                        child: Text(
                          step == 4 ? 'Submit Listing' : 'Continue',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: loading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Publishing your listing…',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Step ${step + 1} of 5',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '• ${_stepTitles[step]}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (step + 1) / 5,
                          minHeight: 6,
                          backgroundColor: AppTheme.primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  error!,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (step == 0) _buildStep0(),
                      if (step == 1) _buildStep1(),
                      if (step == 2) _buildStep2(),
                      if (step == 3) _buildStep3(),
                      if (step == 4) _buildStep4(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStep0() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What are you offering?',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _ServiceTypeCard(
            selected: type == 'vehicle_with_driver',
            icon: Icons.directions_car_filled_outlined,
            title: 'Vehicle with driver',
            subtitle: 'Hire a vehicle together with an active driver.',
            onTap: () => setState(() => type = 'vehicle_with_driver'),
          ),
          const SizedBox(height: 10),
          _ServiceTypeCard(
            selected: type == 'vehicle_without_driver',
            icon: Icons.car_rental_outlined,
            title: 'Vehicle without driver',
            subtitle: 'Self-drive vehicle rental only.',
            onTap: () => setState(() => type = 'vehicle_without_driver'),
          ),
          const SizedBox(height: 10),
          _ServiceTypeCard(
            selected: type == 'driver_only',
            icon: Icons.airline_seat_recline_extra_outlined,
            title: 'Driver only',
            subtitle: 'Experienced driver available for customer vehicles.',
            onTap: () => setState(() => type = 'driver_only'),
          ),
          const SizedBox(height: 22),
          Text(
            'Vehicle category',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _categories
                .map(
                  (cat) => ChoiceChip(
                    avatar: Icon(
                      VehicleCategoryMeta.iconForSlug(cat.$2),
                      size: 16,
                    ),
                    label: Text(cat.$3),
                    selected: categoryId == cat.$1,
                    onSelected: (_) => setState(() => categoryId = cat.$1),
                  ),
                )
                .toList(),
          ),
        ],
      );

  Widget _buildStep1() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Listing Title *',
                  hintText: 'e.g. Toyota KDH Super GL Van for Hire',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText:
                      'Mention routes, special equipment, wedding/airport trips, or terms…',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: manufacturer,
                      decoration: const InputDecoration(
                        labelText: 'Make (e.g. Toyota)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: model,
                      decoration: const InputDecoration(
                        labelText: 'Model (e.g. HiAce)',
                      ),
                    ),
                  ),
                ],
              ),
              if (hasVehicle) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: vehicleNumber,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Registration Number *',
                    hintText: 'e.g. WP CAB-1234',
                    helperText: 'Masked publicly; used for verification.',
                  ),
                ),
              ],
              if (hasDriver) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: driverLicenseNumber,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Driver Licence Number *',
                    helperText:
                        'Stored securely and never shown on public cards.',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: year,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Year'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: passengerCapacity,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Passengers'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: loadCapacity,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Load capacity in kg (optional)',
                  hintText: 'Useful for lorries and pickups',
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildStep2() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: startingPrice,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Starting Price (LKR)',
                        hintText: 'e.g. 150',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: priceUnit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                      items: const [
                        DropdownMenuItem(
                            value: 'per_km', child: Text('Per KM')),
                        DropdownMenuItem(
                            value: 'per_hour', child: Text('Per Hour')),
                        DropdownMenuItem(
                            value: 'per_day', child: Text('Per Day')),
                        DropdownMenuItem(
                            value: 'fixed', child: Text('Fixed Rate')),
                        DropdownMenuItem(
                            value: 'negotiable', child: Text('Negotiable')),
                      ],
                      onChanged: (val) => setState(() => priceUnit = val!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: hasAirConditioning,
                onChanged: (val) => setState(() => hasAirConditioning = val),
                secondary: const Icon(Icons.ac_unit, color: AppTheme.primary),
                title: const Text('Air Conditioned'),
                subtitle: const Text('Vehicle has working A/C'),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: longDistanceAvailable,
                onChanged: (val) =>
                    setState(() => longDistanceAvailable = val),
                secondary:
                    const Icon(Icons.route_outlined, color: AppTheme.primary),
                title: const Text('Long Distance Trips'),
                subtitle: const Text('Available for outstation hires'),
              ),
            ],
          ),
        ),
      );

  Widget _buildStep3() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: area,
                decoration: const InputDecoration(
                  labelText: 'Approximate Service Area / City',
                  hintText: 'e.g. Colombo 03 / Dehiwala',
                  prefixIcon: Icon(Icons.location_city_outlined),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: lat != null && lng != null
                      ? AppTheme.successSoft
                      : AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          lat != null && lng != null
                              ? Icons.gps_fixed
                              : Icons.gps_not_fixed,
                          color: lat != null && lng != null
                              ? AppTheme.success
                              : AppTheme.warningText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            lat != null && lng != null
                                ? 'GPS coordinates captured'
                                : 'GPS location required',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: lat != null && lng != null
                                  ? AppTheme.success
                                  : AppTheme.warningText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lat == null || lng == null
                          ? locationStatus ??
                              'Exact coordinates stay private and are used only for nearby distance sorting.'
                          : '${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)} • Exact location remains private.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: fetchingLocation ? null : detectLocation,
                        icon: fetchingLocation
                            ? const SizedBox.square(
                                dimension: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location),
                        label: Text(fetchingLocation
                            ? 'Detecting location…'
                            : 'Refresh GPS Location'),
                      ),
                    ),
                    if (locationStatus?.contains('turned off') == true)
                      TextButton.icon(
                        onPressed: () =>
                            LocationService().openLocationSettings(),
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Open Location Settings'),
                      ),
                    if (locationStatus?.contains('permanently denied') == true)
                      TextButton.icon(
                        onPressed: () => LocationService().openAppSettings(),
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Open App Settings'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildStep4() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Provider Contacts',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const Spacer(),
                      StatusPill(
                        label: profileContactsValid && providerProfileComplete
                            ? 'Ready'
                            : 'Incomplete',
                        backgroundColor:
                            profileContactsValid && providerProfileComplete
                                ? AppTheme.successSoft
                                : AppTheme.warningBg,
                        foregroundColor:
                            profileContactsValid && providerProfileComplete
                                ? AppTheme.success
                                : AppTheme.warningText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (loadingProfileContacts)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.phone_outlined),
                      title: const Text('Mobile'),
                      subtitle: Text(profilePhone ?? 'Not configured'),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.chat_outlined),
                      title: const Text('WhatsApp'),
                      subtitle: Text(profileWhatsapp ?? 'Not configured'),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: editProfileContacts,
                        icon: const Icon(Icons.manage_accounts_outlined),
                        label: Text(
                          profileContactsValid && providerProfileComplete
                              ? 'Update Provider Profile'
                              : 'Complete Provider Profile',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (hasVehicle) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Vehicle Photos *',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Select 2 clear photos of your vehicle.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (selectedImages.isNotEmpty) ...[
                      Row(
                        children: selectedImages
                            .map(
                              (img) => Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      File(img.path),
                                      height: 110,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: pickImages,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(
                          selectedImages.length == 2
                              ? 'Change Vehicle Photos (2 selected)'
                              : 'Select 2 Vehicle Photos',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (hasDriver) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Driver Photo *',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'A clear portrait photo helps passengers recognise you.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: AppTheme.primarySoft,
                          backgroundImage: driverPhoto == null
                              ? null
                              : FileImage(File(driverPhoto!.path)),
                          child: driverPhoto == null
                              ? const Icon(
                                  Icons.person_outline,
                                  size: 32,
                                  color: AppTheme.primary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: pickDriverPhoto,
                            icon: const Icon(Icons.person_add_alt_1_outlined),
                            label: Text(
                              driverPhoto == null
                                  ? 'Select Driver Photo'
                                  : 'Change Photo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
}

class _ServiceTypeCard extends StatelessWidget {
  const _ServiceTypeCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? AppTheme.primary : AppTheme.scaffoldBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: selected ? Colors.white : AppTheme.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppTheme.primary : AppTheme.mutedInk,
            ),
          ],
        ),
      ),
    );
  }
}
