import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/vendor/models/provider_profile_model.dart';
import 'package:ceylongo/features/vendor/models/vendor_models.dart';
import 'package:ceylongo/features/vendor/screens/vendor_listings_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_real_listing_form_screen.dart';
import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';
import 'package:ceylongo/features/vendor/services/vendor_photo_picker.dart';

class _MemoryStorage extends SecureStorageService {
  String? token;
  _MemoryStorage({this.token});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> clear() async => token = null;
}

class _FakePhotoPicker implements VendorPhotoPicker {
  final VendorListingPhoto photo;
  _FakePhotoPicker(this.photo);

  @override
  Future<VendorListingPhoto?> captureFromCamera() async => photo;

  @override
  Future<List<VendorListingPhoto>> pickFromGallery({
    required int maxCount,
  }) async => [photo];
}

final _draftListing = {
  'listing': {
    'id': 99,
    'category': 'adventure',
    'title': 'Temple Cultural Tour',
    'district': 'Kandy',
    'locality': 'Kandy',
    'price': '5500.00',
  },
  'verification_status': 'draft',
  'is_published': false,
};

void main() {
  testWidgets('bicycle edit hydrates locality and preserves canonical rental details', (tester) async {
    final listing = {
      'listing': {
        'id': 54, 'category': 'bicycle', 'title': 'City bicycle',
        'district': 'Kandy', 'locality': 'Peradeniya',
        'description': 'A bicycle for day trips.', 'price': '1200.00',
        'latitude': '7.254000', 'longitude': '80.596000',
      },
      'verification_status': 'draft',
      'details': {
        'rental': {
          'subtype': 'city',
          'pickup_name': 'Station',
          'pickup_address': 'Station Road',
          'transmission': 'single_speed',
        },
      },
      'photos': [],
    };
    final patches = <Map<String, dynamic>>[];
    Map<String, dynamic>? evidence;
    final service = ProviderApiService(client: MockClient((request) async {
      if (request.method == 'PUT') {
        expect(request.url.path, '/api/v1/provider/listings/54/evidence');
        evidence = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(listing), 200);
      }
      expect(request.url.path, '/api/v1/provider/listings/54');
      if (request.method == 'PATCH') {
        patches.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return http.Response(jsonEncode(listing), 200);
    }));
    await tester.pumpWidget(MaterialApp(home: VendorRealListingFormScreen(
      providerType: 'rental',
      accessToken: 'test-token',
      existing: ProviderRealListingModel.fromMvpJson(listing),
      providerService: service,
      storageService: _MemoryStorage(token: 'test-token'),
    )));
    await tester.pumpAndSettle();
    final city = find.byKey(const Key('real_form_city'));
    expect(tester.widget<TextFormField>(city).controller?.text, 'Peradeniya');
    expect(find.text('Station'), findsOneWidget);
    final notes = find.widgetWithText(TextFormField, 'Review evidence explanation');
    await tester.ensureVisible(notes);
    await tester.enterText(notes, 'The rental business owns this bicycle.');
    final save = find.byKey(const Key('real_listing_save_btn'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(patches, hasLength(2));
    expect(patches.first['category'], 'bicycle');
    expect(patches.first['locality'], 'Peradeniya');
    expect(patches.first['latitude'], '7.254000');
    expect(patches.first['longitude'], '80.596000');
    expect(evidence?['notes'], 'The rental business owns this bicycle.');
    expect(patches.last['rental'], {
      'subtype': 'city', 'pickup_name': 'Station', 'pickup_address': 'Station Road',
      'transmission': 'single_speed',
    });
  });


  setUp(() {
    VendorDemoService.instance.resetToDefaults();
  });

  group('ProviderApiService Listing Create / Edit / Photo Unit Tests', () {
    test('Activity create, PATCH update, and submit payloads', () async {
      final calls = <String>[];
      Map<String, dynamic>? createBody;
      Map<String, dynamic>? patchBody;
      final service = ProviderApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/activities') {
            createBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 10,
                'title': 'Kandy Walk',
                'district': 'Kandy',
                'city': 'Kandy',
                'price': 4500.0,
                'approval_status': 'draft',
              }),
              201,
            );
          }
          if (req.method == 'PATCH' &&
              req.url.path == '/api/v1/provider/activities/10') {
            patchBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 10,
                'title': 'Kandy Heritage Walk',
                'district': 'Kandy',
                'city': 'Kandy',
                'price': 5000.0,
                'approval_status': 'draft',
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/activities/10/submit') {
            return http.Response(
              jsonEncode({
                'id': 10,
                'title': 'Kandy Heritage Walk',
                'district': 'Kandy',
                'city': 'Kandy',
                'price': 5000.0,
                'approval_status': 'pending',
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final created = await service.createActivity('jwt', {
        'title': 'Kandy Walk',
      });
      expect(created.id, 10);
      expect(created.status, 'draft');
      expect(createBody!['title'], 'Kandy Walk');

      final updated = await service.updateActivity('jwt', 10, {
        'title': 'Kandy Heritage Walk',
      });
      expect(updated.title, 'Kandy Heritage Walk');
      expect(patchBody!['title'], 'Kandy Heritage Walk');

      final submitted = await service.submitActivity('jwt', 10);
      expect(submitted.status, 'pending');
      expect(calls, [
        'POST /api/v1/provider/activities',
        'PATCH /api/v1/provider/activities/10',
        'POST /api/v1/provider/activities/10/submit',
      ]);
    });

    test('Rental vehicle create, PATCH, image URL add & delete', () async {
      final calls = <String>[];
      final service = ProviderApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/rentals/vehicles') {
            return http.Response(
              jsonEncode({
                'id': 20,
                'vehicle_name': 'Honda Dio',
                'price_per_day': 3500.0,
                'approval_status': 'pending',
              }),
              201,
            );
          }
          if (req.method == 'PATCH' &&
              req.url.path == '/api/v1/provider/rentals/vehicles/20') {
            return http.Response(
              jsonEncode({
                'id': 20,
                'vehicle_name': 'Honda Dio 2024',
                'price_per_day': 3800.0,
                'status': 'available',
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/rentals/vehicles/20/images') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['image_url'], 'https://cdn.example.com/dio.jpg');
            return http.Response(
              jsonEncode({
                'id': 301,
                'image_url': 'https://cdn.example.com/dio.jpg',
                'is_primary': true,
              }),
              201,
            );
          }
          if (req.method == 'DELETE' &&
              req.url.path ==
                  '/api/v1/provider/rentals/vehicles/20/images/301') {
            return http.Response('', 204);
          }
          return http.Response('{}', 404);
        }),
      );

      final v = await service.createRentalVehicle('jwt', {
        'vehicle_name': 'Honda Dio',
      });
      expect(v.id, 20);
      await service.updateRentalVehicle('jwt', 20, {
        'vehicle_name': 'Honda Dio 2024',
      });
      final img = await service.addRentalVehicleImageUrl(
        'jwt',
        20,
        imageUrl: 'https://cdn.example.com/dio.jpg',
        isPrimary: true,
      );
      expect(img.id, 301);
      await service.deleteRentalVehicleImage('jwt', 20, 301);
      expect(calls, [
        'POST /api/v1/provider/rentals/vehicles',
        'PATCH /api/v1/provider/rentals/vehicles/20',
        'POST /api/v1/provider/rentals/vehicles/20/images',
        'DELETE /api/v1/provider/rentals/vehicles/20/images/301',
      ]);
    });

    test(
      'Artisan & Tour Guide create, update, and multipart image upload',
      () async {
        final calls = <String>[];
        final service = ProviderApiService(
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/artisan-listings') {
              return http.Response(
                jsonEncode({
                  'id': 30,
                  'title': 'Galle Lace',
                  'district': 'Galle',
                  'city': 'Galle',
                }),
                201,
              );
            }
            if (req.method == 'PUT' &&
                req.url.path == '/api/v1/artisan-listings/30') {
              return http.Response(
                jsonEncode({
                  'id': 30,
                  'title': 'Galle Lace Studio',
                  'district': 'Galle',
                  'city': 'Galle',
                }),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/artisan-listings/30/images') {
              expect(
                req.headers['content-type'],
                contains('multipart/form-data'),
              );
              return http.Response(
                jsonEncode({
                  'id': 401,
                  'image_url': '/uploads/lace.jpg',
                  'is_primary': true,
                }),
                201,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/provider/tour-guides') {
              return http.Response(
                jsonEncode({
                  'id': 40,
                  'bio': 'Experienced guide',
                  'base_city': 'Ella',
                  'base_district': 'Badulla',
                }),
                201,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/provider/tour-guides/images') {
              expect(
                req.headers['content-type'],
                contains('multipart/form-data'),
              );
              return http.Response(
                jsonEncode({
                  'id': 501,
                  'image_url': '/uploads/guide.jpg',
                  'is_profile': true,
                }),
                201,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final art = await service.createArtisanListing('jwt', {
          'title': 'Galle Lace',
        });
        expect(art.id, 30);
        await service.updateArtisanListing('jwt', 30, {
          'title': 'Galle Lace Studio',
        });
        final artImg = await service.uploadArtisanListingImage(
          'jwt',
          30,
          filePath: 'lace.jpg',
          isPrimary: true,
          bytesOverride: Uint8List.fromList([0xFF, 0xD8, 0xFF]),
          filenameOverride: 'lace.jpg',
        );
        expect(artImg.id, 401);

        final guide = await service.createTourGuideProfile('jwt', {
          'bio': 'Experienced guide',
        });
        expect(guide.id, 40);
        final guideImg = await service.uploadTourGuideImage(
          'jwt',
          filePath: 'guide.jpg',
          isProfile: true,
          bytesOverride: Uint8List.fromList([0xFF, 0xD8, 0xFF]),
          filenameOverride: 'guide.jpg',
        );
        expect(guideImg.isPrimary, isTrue);
        expect(calls, [
          'POST /api/v1/artisan-listings',
          'PUT /api/v1/artisan-listings/30',
          'POST /api/v1/artisan-listings/30/images',
          'POST /api/v1/provider/tour-guides',
          'POST /api/v1/provider/tour-guides/images',
        ]);
      },
    );
  });

  group('VendorRealListingFormScreen & VendorListingsScreen Widget Tests', () {
    testWidgets(
      'Activity create validates fields, prevents duplicate submit, and refreshes VendorListingsScreen',
      (tester) async {
        var createCalls = 0;
        var listCalls = 0;
        final completer = Completer<void>();

        final service = ProviderApiService(
          client: MockClient((req) async {
            if (req.method == 'GET' && req.url.path == '/api/v1/providers/me') {
              return http.Response(
                jsonEncode({
                  'id': 7,
                  'business_name': 'Kandy Heritage Walks',
                  'provider_type': 'activity',
                  'approval_status': 'approved',
                  'is_active': true,
                }),
                200,
              );
            }
            if (req.method == 'GET' &&
                req.url.path == '/api/v1/provider/listings') {
              listCalls++;
              return http.Response(
                jsonEncode(listCalls == 1 ? [] : [_draftListing]),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/provider/listings') {
              createCalls++;
              final request = jsonDecode(req.body);
              expect(request['category'], 'adventure');
              expect(request['title'], 'Temple Cultural Tour');
              await completer.future;
              return http.Response(jsonEncode(_draftListing), 201);
            }
            if (req.method == 'PATCH' && req.url.path == '/api/v1/provider/listings/99') {
              final payload = jsonDecode(req.body) as Map<String, dynamic>;
              expect(payload['activity']['category'], 'cultural-village');
              expect(payload['activity']['meeting_point'], isNotEmpty);
              return http.Response(jsonEncode(_draftListing), 200);
            }
            if (req.method == 'GET' && req.url.path == '/api/v1/provider/listings/99') {
              return http.Response(jsonEncode(_draftListing), 200);
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: VendorListingsScreen(
              showBottomNav: false,
              providerService: service,
              storageService: _MemoryStorage(token: 'real-jwt'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vendor_add_listing_fab')), findsOneWidget);
        await tester.tap(find.byKey(const Key('vendor_add_listing_fab')));
        await tester.pumpAndSettle();

        expect(
          find.text('Save the listing first to manage its photos.'),
          findsOneWidget,
        );

        // Submit empty -> validation fails, zero API calls
        await tester.ensureVisible(
          find.byKey(const Key('real_listing_save_btn')),
        );
        await tester.tap(find.byKey(const Key('real_listing_save_btn')));
        await tester.pumpAndSettle();
        expect(createCalls, 0);

        await tester.enterText(
          find.byKey(const Key('real_form_title')),
          'Temple Cultural Tour',
        );
        await tester.enterText(
          find.byKey(const Key('real_form_description')),
          'Guided cultural tour around Kandy heritage sites.',
        );
        await tester.enterText(
          find.byKey(const Key('real_form_district')),
          'Kandy',
        );
        await tester.enterText(
          find.byKey(const Key('real_form_city')),
          'Kandy',
        );
        await tester.enterText(
          find.byKey(const Key('real_form_meeting_point')),
          'Temple Gate',
        );
        await tester.enterText(
          find.byKey(const Key('real_form_price')),
          '5500',
        );

        final saveBtn = find.byKey(const Key('real_listing_save_btn'));
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pump();
        // Second tap while in-flight is ignored
        await tester.tap(saveBtn, warnIfMissed: false);
        await tester.pump();
        expect(createCalls, 1);

        completer.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('real_listing_status_banner')),
          findsOneWidget,
        );

        // Navigate back -> VendorListingsScreen refreshes and displays created item
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(find.text('Temple Cultural Tour'), findsOneWidget);
      },
    );

    testWidgets(
      'Artisan edit screen uploads multipart photo via VendorPhotoPicker and handles 401',
      (tester) async {
        final storage = _MemoryStorage(token: 'real-jwt');
        var return401 = false;
        final service = ProviderApiService(
          client: MockClient((req) async {
            if (return401) {
              return http.Response('{"detail":"Expired"}', 401);
            }
            if (req.method == 'GET' &&
                req.url.path == '/api/v1/provider/listings/30') {
              return http.Response(
                jsonEncode({
                  'listing': {'id': 30, 'category': 'artisan', 'media': []},
                }),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/provider/listings/30/photos') {
              return http.Response(
                jsonEncode({
                  'id': 401,
                  'image_url': '/uploads/lace.jpg',
                  'is_primary': true,
                }),
                201,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final existing = const ProviderRealListingModel(
          id: 30,
          category: 'artisan',
          title: 'Galle Lace',
          location: 'Galle',
          status: 'pending',
          rawJson: {
            'id': 30,
            'title': 'Galle Lace',
            'district': 'Galle',
            'city': 'Galle',
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/vendor/login': (_) =>
                  const Scaffold(body: Text('Login Redirect')),
            },
            home: VendorRealListingFormScreen(
              providerType: 'artisan',
              accessToken: 'real-jwt',
              existing: existing,
              providerService: service,
              storageService: storage,
              photoPicker: _FakePhotoPicker(
                const VendorListingPhoto(id: 'p1', path: 'lace.jpg'),
              ),
              photoBytesReader: (_) async => Uint8List.fromList([1, 2, 3]),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final galleryBtn = find.byKey(const Key('real_photo_gallery_btn'));
        await tester.ensureVisible(galleryBtn);
        await tester.tap(galleryBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('/api/v1/provider/listings/30/photos/401'), findsOneWidget);
        final thumbnail = tester.widget<Image>(find.byType(Image).last);
        final image = thumbnail.image as NetworkImage;
        expect(image.headers?['Authorization'], 'Bearer real-jwt');

        // Now trigger 401 on delete image
        return401 = true;
        final deleteBtn = find.byKey(const Key('delete_real_image_401'));
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        expect(storage.token, isNull);
        expect(find.text('Login Redirect'), findsOneWidget);
      },
    );
  });
}
