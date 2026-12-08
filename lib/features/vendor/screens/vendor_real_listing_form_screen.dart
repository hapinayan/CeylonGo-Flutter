import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../../../core/constants/api_constants.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';
import '../models/vendor_models.dart';
import '../services/provider_api_service.dart';
import '../services/vendor_demo_service.dart';
import '../services/vendor_photo_picker.dart';
import '../widgets/vendor_listing_image.dart';

/// Backend-aligned Create / Edit / Photo screen for Real API Mode.
/// Supports `activity`, `rental` (`vehicle_rental`), `artisan`, and `tour_guide`.
class VendorRealListingFormScreen extends StatefulWidget {
  final String providerType;
  final String accessToken;
  final ProviderRealListingModel? existing;
  final ProviderApiService? providerService;
  final SecureStorageService? storageService;
  final VendorPhotoPicker? photoPicker;
  final Future<Uint8List> Function(String path)? photoBytesReader;

  const VendorRealListingFormScreen({
    super.key,
    required this.providerType,
    required this.accessToken,
    this.existing,
    this.providerService,
    this.storageService,
    this.photoPicker,
    this.photoBytesReader,
  });

  @override
  State<VendorRealListingFormScreen> createState() =>
      _VendorRealListingFormScreenState();
}

class _VendorRealListingFormScreenState
    extends State<VendorRealListingFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final ProviderApiService _apiService;
  late final SecureStorageService _storageService;
  late final VendorPhotoPicker _photoPicker;

  late final String _category;
  ProviderRealListingModel? _savedListing;

  // Shared / Activity / Artisan / Rental / Tour Guide controllers
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  // Activity-specific
  String _activityCategory = 'cultural-village';
  String _pricingType = 'per_person';
  final _meetingPointCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '120');
  final _minAgeCtrl = TextEditingController(text: '0');

  // Rental-specific
  String _vehicleType = 'bike';
  String? _rentalSubtype;
  String? _propertyType;
  static const _reviewFields = {
    'latitude': ('Latitude', 11),
    'longitude': ('Longitude', 12),
    'province': ('Province', 80),
    'address': ('Property address', 300),
    'house_rules': ('House rules', 1500),
    'check_in_time': ('Check-in time (HH:mm)', 5),
    'check_out_time': ('Check-out time (HH:mm)', 5),
    'contact': ('Property contact', 120),
    'safety_instructions': ('Activity safety instructions', 2000),
    'notes': ('Review evidence explanation', 2500),
  };
  final _reviewControllers = {
    for (final key in _reviewFields.keys) key: TextEditingController(),
  };
  final _pickupNameCtrl = TextEditingController();
  String _vehicleStatus = 'available';
  final _seatsCtrl = TextEditingController(text: '2');
  final _licensePlateCtrl = TextEditingController();

  // Artisan-specific
  String _craftCategory = 'Batik & Textiles';
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _openingHoursCtrl = TextEditingController();

  // Tour Guide-specific
  String _licenseType = 'national';
  bool _guideAvailable = true;
  final _experienceCtrl = TextEditingController(text: '2');
  final _specialtiesCtrl = TextEditingController();
  final _licenseNumberCtrl = TextEditingController();
  final _maxGroupCtrl = TextEditingController(text: '10');

  bool _isSaving = false;
  bool _isSubmitting = false;
  bool _isLoadingImages = false;
  bool _isUploadingPhoto = false;
  bool _didMutate = false;
  String? _errorMessage;
  String? _statusMessage;
  List<ProviderRealImageModel> _images = const [];
  VendorListingPhoto? _pendingPreviewPhoto;

  static const List<String> _activityCategories = [
    'hiking-trekking', 'wildlife-safari', 'water-activities', 'adventure-sports',
    'cycling', 'cultural-village', 'food-cooking', 'nature-eco',
  ];

  static const List<String> _craftCategories = [
    'Batik & Textiles',
    'Handloom & Weaving',
    'Pottery & Ceramics',
    'Woodcarving & Masks',
    'Jewelry & Gem Craft',
    'Brass & Metalware',
    'Cane, Bamboo & Coir',
    'Traditional Leather',
    'Spices & Herbal Products',
    'Traditional Art & Painting',
    'Other Traditional Craft',
  ];

  bool get _isEdit => _savedListing != null;

  bool get _isRental => _category == 'rental' || _category == 'vehicle_rental';

  bool get _isActivityEditable {
    if (!_isEdit) return true;
    final st = _savedListing!.status.toLowerCase();
    return const {'draft', 'rejected', 'more_evidence_required'}.contains(st);
  }

  @override
  void initState() {
    super.initState();
    _apiService = widget.providerService ?? ProviderApiService();
    _storageService = widget.storageService ?? SecureStorageService();
    _photoPicker = widget.photoPicker ?? ImagePickerVendorPhotoPicker();
    _category = (widget.existing?.category ?? widget.providerType).trim().toLowerCase();
    _savedListing = widget.existing;
    _populateFromExisting();
    if (_isEdit) {
      _loadImages();
    }
  }

  void _populateFromExisting() {
    final item = widget.existing;
    if (item == null) return;
    final listing = item.rawJson;
    final details = listing['details'];
    final categoryDetails = details is Map ? details[listing['category']] ??
        details[listing['category'] == 'adventure' ? 'activity' :
            const {'bike', 'bicycle'}.contains(listing['category']) ? 'rental' : listing['category']] : null;
    final raw = <String, dynamic>{
      ...listing,
      if (details is Map<String, dynamic>) ...details,
      if (categoryDetails is Map<String, dynamic>) ...categoryDetails,
    };

    final homestayMetadata = raw['homestay_metadata'];
    _propertyType = homestayMetadata is Map
        ? homestayMetadata['property_type'] as String? : null;
    for (final entry in _reviewControllers.entries) {
      final value = raw[entry.key]?.toString() ?? '';
      entry.value.text = entry.key.endsWith('_time') && value.length > 5
          ? value.substring(0, 5) : value;
    }

    _titleCtrl.text = (raw['title'] ?? raw['vehicle_name'] ?? item.title)
        .toString();
    _descriptionCtrl.text =
        (raw['description'] ?? raw['bio'] ?? item.description ?? '').toString();
    _districtCtrl.text = (raw['district'] ?? raw['base_district'] ?? '')
        .toString();
    _cityCtrl.text = (raw['locality'] ?? raw['city'] ?? raw['base_city'] ?? '').toString();

    if (item.price != null) {
      _priceCtrl.text = (listing['price'] ?? item.price).toString();
    }

    if (_category == 'activity') {
      final cat = (categoryDetails is Map ? categoryDetails['category'] : raw['category'])?.toString();
      if (cat != null && _activityCategories.contains(cat)) {
        _activityCategory = cat;
      }
      final pt = raw['pricing_type']?.toString();
      if (pt == 'per_person' || pt == 'per_group') {
        _pricingType = pt!;
      }
      _meetingPointCtrl.text = (raw['meeting_point'] ?? '').toString();
      if (raw['duration_minutes'] != null) {
        _durationCtrl.text = raw['duration_minutes'].toString();
      }
      if (raw['max_participants'] != null) {
        _maxGroupCtrl.text = raw['max_participants'].toString();
      }
      if (raw['minimum_age'] != null) {
        _minAgeCtrl.text = raw['minimum_age'].toString();
      }
    } else if (_isRental) {
      final rental = categoryDetails ?? raw['rental'];
      if (rental is Map) {
        _rentalSubtype = rental['subtype']?.toString();
        _pickupNameCtrl.text = rental['pickup_name']?.toString() ?? '';
      }
      final vt = (listing['category'] ?? raw['vehicle_type'])?.toString();
      if (vt == 'bike' || vt == 'bicycle' || (!ApiConstants.academicMvp && vt == 'tuk_tuk')) {
        _vehicleType = vt!;
      }
      final st = raw['status']?.toString();
      if (st == 'available' || st == 'unavailable' || st == 'retired') {
        _vehicleStatus = st!;
      }
      if (raw['seating_capacity'] != null) {
        _seatsCtrl.text = raw['seating_capacity'].toString();
      }
      _licensePlateCtrl.text = (raw['license_plate'] ?? '').toString();
    } else if (_category == 'artisan') {
      final cc = raw['craft_category']?.toString();
      if (cc != null && _craftCategories.contains(cc)) {
        _craftCategory = cc;
      }
      _addressCtrl.text = (raw['address'] ?? '').toString();
      _phoneCtrl.text = (raw['phone'] ?? '').toString();
      _openingHoursCtrl.text = (raw['opening_hours'] ?? '').toString();
    } else if (_category == 'tour_guide') {
      final lt = raw['license_type']?.toString();
      if (lt == 'national' ||
          lt == 'chauffeur' ||
          lt == 'site' ||
          lt == 'area') {
        _licenseType = lt!;
      }
      _guideAvailable = raw['is_available'] != false;
      if (raw['years_of_experience'] != null) {
        _experienceCtrl.text = raw['years_of_experience'].toString();
      }
      _specialtiesCtrl.text = (raw['specialties'] ?? '').toString();
      _licenseNumberCtrl.text = (raw['license_number'] ?? '').toString();
      if (raw['max_group_size'] != null) {
        _maxGroupCtrl.text = raw['max_group_size'].toString();
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _priceCtrl.dispose();
    _meetingPointCtrl.dispose();
    _durationCtrl.dispose();
    _minAgeCtrl.dispose();
    _seatsCtrl.dispose();
    _pickupNameCtrl.dispose();
    _licensePlateCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _openingHoursCtrl.dispose();
    _experienceCtrl.dispose();
    _specialtiesCtrl.dispose();
    _licenseNumberCtrl.dispose();
    _maxGroupCtrl.dispose();
    for (final controller in _reviewControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _handleUnauthorized() async {
    try {
      if (!await _storageService.clearIfTokenMatches(widget.accessToken)) return;
    } on SecureStorageException catch (_) {}
    VendorDemoService.instance.signOutVendor();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/vendor/login',
      (route) => false,
    );
  }

  Future<void> _loadImages() async {
    final listing = _savedListing;
    if (listing == null) return;
    setState(() => _isLoadingImages = true);
    try {
      final fetched = await _apiService.getListingPhotos(
        widget.accessToken,
        listing.id,
      );
      if (!mounted) return;
      setState(() {
        _images = fetched;
        _isLoadingImages = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() => _isLoadingImages = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingImages = false);
    }
  }

  Future<void> _onSave() async {
    if (_isSaving) return;
    setState(() {
      _errorMessage = null;
      _statusMessage = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_isActivityEditable) return;

    setState(() => _isSaving = true);
    try {
      final category = switch (_category) {
        'activity' => 'adventure',
        'tour_guide' => 'guide',
        'rental' || 'vehicle_rental' => _vehicleType,
        _ => _category,
      };
      if (!const {
        'adventure',
        'guide',
        'bike',
        'bicycle',
        'artisan',
        'homestay',
      }.contains(category)) {
        throw const ApiError(
          statusCode: 422,
          code: 'UNSUPPORTED_CATEGORY',
          message: 'Choose a supported listing category.',
        );
      }
      final original = widget.existing?.rawJson;
      final rawDetails = original?['details'];
      final originalHomestayMetadata = original?['homestay_metadata'];
      String field(String name) => _reviewControllers[name]!.text.trim();
      const homestayFields = [
        'province', 'address', 'house_rules', 'check_in_time', 'check_out_time', 'contact',
      ];
      Map<String, dynamic> existingDetails(String key) {
        final value = rawDetails is Map ? rawDetails[key] : null;
        return value is Map<String, dynamic> ? value : const {};
      }
      final metadata = <String, dynamic>{
        if (category == 'homestay') ...{
          for (final key in homestayFields)
            if (field(key).isNotEmpty) key: field(key),
          if (_propertyType != null)
            'metadata': {
              if (originalHomestayMetadata is Map<String, dynamic>) ...originalHomestayMetadata,
              'property_type': _propertyType,
            },
        },
        if (category == 'adventure')
          'activity': {
            ...existingDetails('activity'),
            'category': _activityCategory,
            'meeting_point': _meetingPointCtrl.text.trim(),
            'duration_minutes': int.tryParse(_durationCtrl.text.trim()),
            'minimum_age': int.tryParse(_minAgeCtrl.text.trim()),
            if (field('safety_instructions').isNotEmpty)
              'safety_instructions': field('safety_instructions'),
            'max_participants': int.tryParse(_maxGroupCtrl.text.trim()),
          },
        if (category == 'bike' || category == 'bicycle')
          'rental': {
            ...existingDetails('rental'),
            'subtype': _rentalSubtype,
            'pickup_name': _pickupNameCtrl.text.trim(),
            if (category == 'bike') 'seating_capacity': int.tryParse(_seatsCtrl.text.trim()),
          },
        if (category == 'artisan')
          'artisan': {
            ...existingDetails('artisan'),
            'craft_category': _craftCategory,
            if (_phoneCtrl.text.trim().isNotEmpty) 'phone': _phoneCtrl.text.trim(),
            if (_openingHoursCtrl.text.trim().isNotEmpty)
              'opening_hours': _openingHoursCtrl.text.trim(),
          },
        if (category == 'guide')
          'guide': {
            ...existingDetails('guide'),
            'years_of_experience': int.tryParse(_experienceCtrl.text.trim()) ?? 0,
          },
      };
      final wasCreate = !_isEdit;
      var result = await _apiService.saveListing(widget.accessToken, {
        'category': category,
        'title': _titleCtrl.text.trim(),
        'description': _descriptionCtrl.text.trim(),
        'district': _districtCtrl.text.trim(),
        'locality': _cityCtrl.text.trim(),
        if (field('latitude').isNotEmpty) 'latitude': field('latitude'),
        if (field('longitude').isNotEmpty) 'longitude': field('longitude'),
        if (double.tryParse(_priceCtrl.text.trim()) != null)
          'price': _priceCtrl.text.trim(),
      }, listingId: _savedListing?.id);
      if (!mounted) return;
      if (metadata.isNotEmpty) {
        // Preserve the draft ID if the metadata save fails so retry updates it.
        _savedListing = result;
        _didMutate = true;
        result = await _apiService.saveListing(widget.accessToken, metadata, listingId: result.id);
        if (!mounted) return;
      }
      final notes = field('notes');
      final originalNotes = rawDetails is Map ? rawDetails['notes'] as String? : null;
      if (category != 'homestay' && notes != (originalNotes ?? '')) {
        _savedListing = result;
        _didMutate = true;
        final links = rawDetails is Map ? rawDetails['links'] : null;
        result = await _apiService.saveListingEvidence(
          widget.accessToken, result.id, notes: notes, links: links is List ? links : [],
        );
        if (!mounted) return;
      }
      setState(() {
        _isSaving = false;
        _savedListing = result;
        _didMutate = true;
        _statusMessage = wasCreate
            ? 'Listing created on server.'
            : 'Listing updated on server.';
      });
      await _loadImages();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Failed to save listing. Please try again.';
      });
    }
  }

  Future<void> _onSubmitActivityForReview() async {
    if (_isSubmitting || _savedListing == null) {
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final updated = await _apiService.changeListingPublication(
        widget.accessToken,
        _savedListing!.id,
        'submit',
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _savedListing = updated;
        _didMutate = true;
        _statusMessage = 'Listing submitted for admin review.';
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    }
  }

  Future<void> _onPickAndUploadPhoto(bool fromCamera) async {
    if (_isUploadingPhoto || _savedListing == null) return;
    setState(() {
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      VendorListingPhoto? picked;
      if (fromCamera) {
        picked = await _photoPicker.captureFromCamera();
      } else {
        final list = await _photoPicker.pickFromGallery(maxCount: 1);
        if (list.isNotEmpty) picked = list.first;
      }
      if (picked == null || !mounted) return;

      setState(() {
        _pendingPreviewPhoto = picked;
        _isUploadingPhoto = true;
      });

      final bytes = widget.photoBytesReader != null
          ? await widget.photoBytesReader!(picked.path)
          : null;

      final uploaded = await _apiService.uploadListingPhoto(
        widget.accessToken,
        _savedListing!.id,
        filePath: picked.path,
        bytesOverride: bytes,
      );
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _pendingPreviewPhoto = null;
        _images = [..._images, uploaded];
        _didMutate = true;
        _statusMessage = 'Photo uploaded successfully.';
      });
    } on VendorPhotoException catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _pendingPreviewPhoto = null;
        _errorMessage = e.message;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isUploadingPhoto = false;
        _errorMessage = e.message;
      });
    }
  }

  Future<void> _onDeleteImage(ProviderRealImageModel img) async {
    final listing = _savedListing;
    if (listing == null || _isUploadingPhoto) return;
    setState(() {
      _isUploadingPhoto = true;
      _errorMessage = null;
    });
    try {
      await _apiService.removeListingPhoto(
        widget.accessToken,
        listing.id,
        img.id,
      );
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _images = _images.where((e) => e.id != img.id).toList();
        _didMutate = true;
        _statusMessage = 'Image deleted.';
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isUploadingPhoto = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _didMutate);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _didMutate),
          ),
          title: Text(
            _isEdit ? 'Edit Listing' : 'Create Listing',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryNavy,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_errorMessage != null)
                    Container(
                      key: const Key('real_listing_error_banner'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppTheme.errorRed),
                      ),
                    ),
                  if (_statusMessage != null)
                    Container(
                      key: const Key('real_listing_status_banner'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: const TextStyle(color: Color(0xFF065F46)),
                      ),
                    ),
                  if (!_isActivityEditable)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Text(
                        'Only draft or rejected activities can be edited (current status: ${_savedListing!.status}).',
                        style: const TextStyle(color: Color(0xFF92400E)),
                      ),
                    ),
                  ..._buildCategoryFields(),
                  if (ApiConstants.academicMvp) ..._buildReviewFields(),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      key: const Key('real_listing_save_btn'),
                      onPressed: (_isSaving || !_isActivityEditable)
                          ? null
                          : _onSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryNavy,
                        foregroundColor: Colors.white,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isEdit ? 'Save Changes' : 'Create Listing'),
                    ),
                  ),
                  if (_isEdit && const {'draft', 'rejected', 'more_evidence_required'}
                      .contains(_savedListing!.status.toLowerCase())) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      key: const Key('submit_activity_review_btn'),
                      onPressed: _isSubmitting
                          ? null
                          : _onSubmitActivityForReview,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Submit Activity for Admin Review'),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _buildPhotoSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildReviewFields() {
    final homestay = _category == 'homestay';
    final keys = [
      'latitude', 'longitude',
      if (homestay) ...[
        'province', 'address', 'house_rules', 'check_in_time', 'check_out_time', 'contact',
      ],
      if (_category == 'activity') 'safety_instructions',
      if (!homestay) 'notes',
    ];
    return [
      if (homestay)
        DropdownButtonFormField<String>(
          initialValue: _propertyType,
          decoration: const InputDecoration(labelText: 'Property type'),
          items: [
            for (final value in ['house', 'apartment', 'bungalow', 'villa', 'guesthouse', 'cottage', 'other'])
              DropdownMenuItem(value: value, child: Text(value)),
          ],
          onChanged: (value) => setState(() => _propertyType = value),
        ),
      for (final key in keys) ...[
        const SizedBox(height: 12),
        TextFormField(
          controller: _reviewControllers[key],
          decoration: InputDecoration(labelText: _reviewFields[key]!.$1),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.length > _reviewFields[key]!.$2) return 'Value is too long.';
            if (key == 'latitude' || key == 'longitude') {
              final other = key == 'latitude' ? 'longitude' : 'latitude';
              if (text.isEmpty) {
                return _reviewControllers[other]!.text.trim().isEmpty
                    ? null : 'Enter both coordinates.';
              }
              final limit = key == 'latitude' ? 90 : 180;
              final number = double.tryParse(text);
              if (number == null || number.abs() > limit ||
                  !RegExp(r'^-?\d{1,3}(?:\.\d{1,6})?$').hasMatch(text)) {
                return 'Enter a coordinate between -$limit and $limit.';
              }
            }
            if (key.endsWith('_time') && text.isNotEmpty &&
                !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(text)) {
              return 'Use 24-hour time, for example 14:00.';
            }
            return null;
          },
        ),
      ],
    ];
  }

  List<Widget> _buildCategoryFields() {
    if (_category == 'activity') {
      return [
        TextFormField(
          key: const Key('real_form_title'),
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Activity Title *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 2 ? 'Minimum 2 characters.' : null,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _activityCategory,
          decoration: const InputDecoration(
            labelText: 'Activity Category *',
            border: OutlineInputBorder(),
          ),
          items: _activityCategories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) =>
              setState(() => _activityCategory = v ?? _activityCategory),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('real_form_description'),
          controller: _descriptionCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Description *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 10 ? 'Minimum 10 characters.' : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_district'),
                controller: _districtCtrl,
                decoration: const InputDecoration(
                  labelText: 'District *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 2
                    ? 'Minimum 2 characters.'
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_city'),
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'City *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 2
                    ? 'Minimum 2 characters.'
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('real_form_meeting_point'),
          controller: _meetingPointCtrl,
          decoration: const InputDecoration(
            labelText: 'Meeting Point *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 2 ? 'Minimum 2 characters.' : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_duration'),
                controller: _durationCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Duration (min) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  return (n == null || n <= 0) ? 'Must be > 0.' : null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_min_age'),
                controller: _minAgeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Min Age',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0 || n > 120) ? '0..120' : null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _pricingType,
                decoration: const InputDecoration(
                  labelText: 'Pricing Type *',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'per_person',
                    child: Text('Per Person'),
                  ),
                  DropdownMenuItem(
                    value: 'per_group',
                    child: Text('Per Group'),
                  ),
                ],
                onChanged: (v) =>
                    setState(() => _pricingType = v ?? _pricingType),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_price'),
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Price (LKR) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0) ? 'Invalid price.' : null;
                },
              ),
            ),
          ],
        ),
      ];
    }

    if (_isRental) {
      return [
        DropdownButtonFormField<String>(
          key: ValueKey(_vehicleType),
          initialValue: _rentalSubtype,
          decoration: const InputDecoration(labelText: 'Vehicle subtype'),
          items: [
            for (final subtype in (_vehicleType == 'bike'
                ? const ['motorcycle', 'scooter']
                : const ['city', 'mountain', 'road', 'hybrid']))
              DropdownMenuItem(value: subtype, child: Text(subtype)),
          ],
          onChanged: (value) => setState(() => _rentalSubtype = value),
          validator: (value) => value == null ? 'Select a vehicle subtype' : null,
        ),
        TextFormField(
          controller: _pickupNameCtrl,
          decoration: const InputDecoration(labelText: 'Pickup location name'),
          validator: (value) => (value ?? '').trim().isEmpty ? 'Enter the pickup location' : null,
        ),
        DropdownButtonFormField<String>(
          key: const Key('real_form_vehicle_type'),
          initialValue: _vehicleType,
          decoration: const InputDecoration(
            labelText: 'Vehicle Type *',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'bike', child: Text('Motorbike / Scooter')),
            DropdownMenuItem(value: 'bicycle', child: Text('Bicycle')),
            if (!ApiConstants.academicMvp) DropdownMenuItem(value: 'tuk_tuk', child: Text('Tuk-Tuk')),
          ],
          onChanged: (v) {
            setState(() {
              if (v != null && v != _vehicleType) {
                _vehicleType = v;
                _rentalSubtype = null;
              }
              if (_vehicleType == 'tuk_tuk' &&
                  (int.tryParse(_seatsCtrl.text) ?? 0) < 3) {
                _seatsCtrl.text = '3';
              } else if (_vehicleType == 'bicycle') {
                _seatsCtrl.text = '1';
              }
            });
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('real_form_title'),
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Vehicle Name *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 2 ? 'Minimum 2 characters.' : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_price'),
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Daily Rate (LKR) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n <= 0) ? 'Must be > 0.' : null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_seats'),
                controller: _seatsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Seats *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || n < 1 || n > 10) return '1..10';
                  if (_vehicleType == 'tuk_tuk' && (n < 3 || n > 4)) {
                    return 'Tuk-tuk: 3..4';
                  }
                  if ((_vehicleType == 'bike' || _vehicleType == 'bicycle') &&
                      n > 2) {
                    return 'Max 2 seats';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_district'),
                controller: _districtCtrl,
                decoration: const InputDecoration(
                  labelText: 'District',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_city'),
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'City',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('real_form_description'),
          controller: _descriptionCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Description',
            border: OutlineInputBorder(),
          ),
        ),
        if (_isEdit) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _vehicleStatus,
            decoration: const InputDecoration(
              labelText: 'Availability Status',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'available', child: Text('Available')),
              DropdownMenuItem(
                value: 'unavailable',
                child: Text('Unavailable'),
              ),
              DropdownMenuItem(value: 'retired', child: Text('Retired')),
            ],
            onChanged: (v) =>
                setState(() => _vehicleStatus = v ?? _vehicleStatus),
          ),
        ],
      ];
    }

    if (_category == 'artisan') {
      return [
        TextFormField(
          key: const Key('real_form_title'),
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Artisan Business Title *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 2 ? 'Minimum 2 characters.' : null,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _craftCategory,
          decoration: const InputDecoration(
            labelText: 'Craft Category *',
            border: OutlineInputBorder(),
          ),
          items: _craftCategories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (v) =>
              setState(() => _craftCategory = v ?? _craftCategory),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_district'),
                controller: _districtCtrl,
                decoration: const InputDecoration(
                  labelText: 'District *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 2
                    ? 'Minimum 2 characters.'
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_city'),
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'City *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 2
                    ? 'Minimum 2 characters.'
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('real_form_description'),
          controller: _descriptionCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Craft Story & Description',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _addressCtrl,
          decoration: const InputDecoration(
            labelText: 'Workshop Address',
            border: OutlineInputBorder(),
          ),
        ),
      ];
    }

    if (_category == 'tour_guide') {
      return [
        TextFormField(
          controller: _titleCtrl,
          decoration: const InputDecoration(labelText: 'Guide listing title'),
          validator: (value) => (value ?? '').trim().isEmpty ? 'Enter a listing title' : null,
        ),
        TextFormField(
          key: const Key('real_form_description'),
          controller: _descriptionCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Tour Guide Bio *',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().length ?? 0) < 10 ? 'Minimum 10 characters.' : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_price'),
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Daily Rate (LKR) *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = double.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0) ? 'Invalid rate.' : null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _experienceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Experience (yrs)',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('real_form_district'),
                controller: _districtCtrl,
                decoration: const InputDecoration(
                  labelText: 'Base District *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Required.' : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                key: const Key('real_form_city'),
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'Base City *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Required.' : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _licenseType,
          decoration: const InputDecoration(
            labelText: 'Guide License Type',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'national', child: Text('National Guide')),
            DropdownMenuItem(
              value: 'chauffeur',
              child: Text('Chauffeur Guide'),
            ),
            DropdownMenuItem(value: 'site', child: Text('Site Guide')),
            DropdownMenuItem(value: 'area', child: Text('Area Guide')),
          ],
          onChanged: (v) => setState(() => _licenseType = v ?? _licenseType),
        ),
        if (_isEdit)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Available for Bookings'),
            value: _guideAvailable,
            onChanged: (v) => setState(() => _guideAvailable = v),
          ),
      ];
    }

    if (_category == 'homestay') {
      return [
        TextFormField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Homestay title'),
          validator: (value) => (value ?? '').trim().isEmpty ? 'Enter a title' : null),
        TextFormField(controller: _descriptionCtrl, decoration: const InputDecoration(labelText: 'Description')),
        TextFormField(controller: _districtCtrl, decoration: const InputDecoration(labelText: 'District')),
        TextFormField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'Locality')),
        TextFormField(controller: _priceCtrl, decoration: const InputDecoration(labelText: 'Nightly price (LKR)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true)),
      ];
    }
    return [Text('Unsupported provider category: $_category')];
  }

  Widget _buildPhotoSection() {
    if (!_isEdit) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Text(
          'Save the listing first to manage its photos.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Photos',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('real_photo_gallery_btn'),
                onPressed: _isUploadingPhoto
                    ? null
                    : () => _onPickAndUploadPhoto(false),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Gallery'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('real_photo_camera_btn'),
                onPressed: _isUploadingPhoto
                    ? null
                    : () => _onPickAndUploadPhoto(true),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Camera'),
              ),
            ),
          ],
        ),
        if (_pendingPreviewPhoto != null) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: VendorListingImage(
                photo: _pendingPreviewPhoto,
                fallbackIcon: Icons.image_outlined,
              ),
            ),
          ),
        ],
        if (_isLoadingImages || _isUploadingPhoto)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_images.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'No photos uploaded yet.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
          )
        else
          ..._images.map(
            (img) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ApiConstants.academicMvp && _savedListing != null
                  ? Image.network(
                      ApiConstants.resolveMediaUrl(
                        '/api/v1/provider/listings/${_savedListing!.id}/photos/${img.id}',
                      ),
                      headers: ApiConstants.authHeaders(widget.accessToken),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                    )
                  : const Icon(Icons.image_outlined),
              title: Text(
                img.imageUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
              subtitle: img.isPrimary ? const Text('Primary') : null,
              trailing: IconButton(
                key: Key('delete_real_image_${img.id}'),
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppTheme.errorRed,
                ),
                onPressed: () => _onDeleteImage(img),
              ),
            ),
          ),
      ],
    );
  }
}
