import 'dart:ui' as ui;

import 'package:ceylongo/features/categories/models/discovery_models.dart';
import 'package:ceylongo/features/destinations/destination.dart';
import 'package:ceylongo/features/destinations/destination_cover.dart';
import 'package:ceylongo/features/destinations/destination_photo_credits.dart';
import 'package:ceylongo/features/destinations/destination_photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'all 26 destinations have unique decodable photos and offline credits',
    () async {
      expect(
        destinationPhotos.keys.toSet(),
        destinations.map((item) => item.name).toSet(),
      );
      expect(
        destinationPhotos.values.map((photo) => photo.asset).toSet(),
        hasLength(26),
      );
      final credits = await rootBundle.loadString(destinationPhotoCreditsAsset);
      for (final entry in destinationPhotos.entries) {
        final photo = entry.value;
        final bytes = await rootBundle.load(photo.asset);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        final frame = await codec.getNextFrame();
        expect(
          (frame.image.width, frame.image.height),
          (1080, 660),
          reason: entry.key,
        );
        frame.image.dispose();
        codec.dispose();
        expect(credits, contains(photo.asset.split('/').last));
        expect(credits, contains(photo.subject));
      }
      expect(
        RegExp(r'https://commons\.wikimedia\.org/').allMatches(credits),
        hasLength(26),
      );
    },
  );

  testWidgets(
    'destination cover uses bundled photos and gives an accessible fallback',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 120,
              child: DestinationCover(
                destination: Destination.town('Ella', 'Badulla'),
              ),
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        destinationPhotos['Ella']!.asset,
      );
      expect(image.semanticLabel, 'Nine Arch Bridge');
      expect(image.fit, BoxFit.cover);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DestinationCover(
              destination: Destination.district('Unknown'),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.landscape_outlined), findsOneWidget);
    },
  );

  test('listing display can select a verified alternate photo from the same listing', () {
    final stay = HomestayListingModel.fromJson({
      'id': 229,
      'media': [
        {'image_url': '/api/v1/listings/229/photos/227'},
        {'image_url': '/api/v1/listings/229/photos/400'},
      ],
    });
    expect(stay.displayCoverImageUrl, endsWith('/photos/400'));
    expect(
      rentalImageForDisplay(182, [
        '/api/v1/listings/182/photos/180',
        '/api/v1/listings/182/photos/420',
      ]),
      endsWith('/photos/420'),
    );
  });
}
