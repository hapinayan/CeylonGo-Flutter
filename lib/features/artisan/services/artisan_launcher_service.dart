import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/theme/app_theme.dart';

/// Service providing external intent helpers, coordinate calculations,
/// and graceful clipboard fallback dialogs for seller contact and maps.
class ArtisanLauncherService {
  const ArtisanLauncherService();

  /// Optional test hook to intercept external URL launches deterministically.
  @visibleForTesting
  static Future<bool> Function(Uri uri, LaunchMode mode)? launchUrlOverride;

  static Future<bool> _openUri(Uri uri, LaunchMode mode) async {
    final override = launchUrlOverride;
    if (override != null) {
      return override(uri, mode);
    }
    return launchUrl(uri, mode: mode);
  }

  /// Validates that [latitude] and [longitude] are finite WGS84 coordinates.
  static bool hasValidCoordinates(double? latitude, double? longitude) {
    if (latitude == null || longitude == null) return false;
    if (!latitude.isFinite || !longitude.isFinite) return false;
    return latitude >= -90.0 &&
        latitude <= 90.0 &&
        longitude >= -180.0 &&
        longitude <= 180.0;
  }

  /// Calculate distance between two coordinates in kilometers using Haversine formula.
  static double calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) *
            math.cos(_deg2rad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _deg2rad(double deg) => deg * (math.pi / 180.0);

  /// Builds a Google Maps search/directions URL for given coordinates.
  static String buildGoogleMapsUrl(double latitude, double longitude) {
    return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
  }

  /// Builds a Google Maps turn-by-turn directions URL for given coordinates.
  static String buildGoogleMapsDirectionsUrl(
    double latitude,
    double longitude,
  ) {
    return 'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude';
  }

  /// Formats a human-readable workshop address string from available parts.
  static String formatWorkshopAddress({
    String? address,
    String? city,
    String? district,
  }) {
    final parts = <String>[];
    if (address != null && address.trim().isNotEmpty) {
      parts.add(address.trim());
    }
    if (city != null && city.trim().isNotEmpty) {
      parts.add(city.trim());
    }
    if (district != null && district.trim().isNotEmpty) {
      parts.add('${district.trim()} District');
    }
    if (parts.isNotEmpty) {
      parts.add('Sri Lanka');
    }
    return parts.join(', ');
  }

  /// Formats coordinates cleanly for display and clipboard copy.
  static String formatCoordinates(double latitude, double longitude) {
    return '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
  }

  /// Launches Google Maps directions for valid coordinates, falling back to
  /// in-app browser Maps and finally a copyable fallback dialog.
  static Future<void> launchDirections(
    BuildContext context, {
    required String title,
    required double? latitude,
    required double? longitude,
    String? address,
    String? city,
    String? district,
  }) async {
    if (!hasValidCoordinates(latitude, longitude)) {
      final formattedAddress = formatWorkshopAddress(
        address: address,
        city: city,
        district: district,
      );
      if (formattedAddress.isNotEmpty && context.mounted) {
        await copyToClipboard(context, formattedAddress, 'Workshop address');
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workshop coordinates are unavailable.'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
      return;
    }

    final lat = latitude!;
    final lng = longitude!;
    final directionsUri = Uri.parse(buildGoogleMapsDirectionsUrl(lat, lng));
    final mapsSearchUri = Uri.parse(buildGoogleMapsUrl(lat, lng));

    // 1. Try external Google Maps / default map app first.
    for (final uri in [directionsUri, mapsSearchUri]) {
      try {
        if (await _openUri(uri, LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // Continue to browser fallback.
      }
    }

    // 2. Fall back to browser-based Google Maps.
    try {
      if (await _openUri(directionsUri, LaunchMode.inAppBrowserView)) {
        return;
      }
    } catch (_) {
      // Continue to copyable fallback dialog.
    }

    // 3. Final fallback: show dialog with Copy Address, Copy Coordinates, and Copy Maps Link.
    if (context.mounted) {
      showDirectionsModal(
        context,
        title: title,
        latitude: lat,
        longitude: lng,
        address: address,
        city: city,
        district: district,
      );
    }
  }

  /// Builds a WhatsApp chat link for a phone number.
  static String? buildWhatsAppUrl(String? rawPhone) {
    if (rawPhone == null || rawPhone.trim().isEmpty) return null;
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    // Normalize Sri Lankan local numbers (07X... -> 947X...)
    final normalized = digits.startsWith('0')
        ? '94${digits.substring(1)}'
        : digits;
    return 'https://wa.me/$normalized';
  }

  /// Builds a standard mailto: URI string.
  static String? buildMailtoUrl(String? email, String subject) {
    if (email == null || email.trim().isEmpty) return null;
    final encodedSubject = Uri.encodeComponent(subject);
    return 'mailto:${email.trim()}?subject=$encodedSubject';
  }

  /// Builds a public shareable URL.
  static String buildPublicShareUrl(String entityType, int id) {
    final base = ApiConstants.baseUrl;
    return '$base/artisan/$entityType/$id';
  }

  /// Copy text to system clipboard with a SnackBar notice.
  static Future<void> copyToClipboard(
    BuildContext context,
    String text,
    String label,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label copied to clipboard'),
          backgroundColor: AppTheme.primaryNavy,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// Normalizes a public http(s) website URL, returning null if empty/invalid.
  static String? normalizeWebsiteUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if ((uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return trimmed;
    }
    return null;
  }

  /// Launches an external URI and falls back to copying [fallbackValue] on failure.
  static Future<void> launchOrCopy(
    BuildContext context, {
    required String uriString,
    required String fallbackValue,
    required String fallbackLabel,
  }) async {
    final uri = Uri.tryParse(uriString);
    if (uri != null) {
      try {
        if (await _openUri(uri, LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {
        // Fall back to clipboard when the platform cannot open the external app.
      }
    }
    if (context.mounted) {
      await copyToClipboard(context, fallbackValue, fallbackLabel);
    }
  }

  static Future<void> launchPhoneCall(BuildContext context, String phone) {
    final cleaned = phone.trim().replaceAll(RegExp(r'[^\d+]'), '');
    return launchOrCopy(
      context,
      uriString: 'tel:$cleaned',
      fallbackValue: phone.trim(),
      fallbackLabel: 'Phone number',
    );
  }

  static Future<void> launchWhatsApp(
    BuildContext context, {
    String? phone,
    String? whatsappLink,
  }) {
    final link = (whatsappLink != null && whatsappLink.trim().isNotEmpty)
        ? whatsappLink.trim()
        : buildWhatsAppUrl(phone);
    if (link == null) return Future.value();
    return launchOrCopy(
      context,
      uriString: link,
      fallbackValue: link,
      fallbackLabel: 'WhatsApp link',
    );
  }

  static Future<void> launchEmail(
    BuildContext context,
    String email, {
    String subject = 'Artisan Workshop Inquiry',
  }) {
    final mailto = buildMailtoUrl(email, subject);
    return launchOrCopy(
      context,
      uriString: mailto ?? 'mailto:${email.trim()}',
      fallbackValue: email.trim(),
      fallbackLabel: 'Email address',
    );
  }

  static Future<void> launchWebsite(BuildContext context, String websiteUrl) {
    final normalized = normalizeWebsiteUrl(websiteUrl);
    if (normalized == null) return Future.value();
    return launchOrCopy(
      context,
      uriString: normalized,
      fallbackValue: normalized,
      fallbackLabel: 'Website link',
    );
  }

  /// Displays Contact Seller Modal Sheet with phone, WhatsApp, email, website, and copy options.
  static void showContactModal(
    BuildContext context, {
    required String title,
    String? phone,
    String? whatsappNumber,
    String? whatsappLink,
    String? email,
    String? websiteUrl,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final hasPhone = phone != null && phone.trim().isNotEmpty;
        final chatLink = normalizeWebsiteUrl(whatsappLink) ??
            buildWhatsAppUrl(whatsappNumber);
        final hasEmail = email != null && email.trim().isNotEmpty;
        final normalizedWebsite = normalizeWebsiteUrl(websiteUrl);
        final hasWebsite = normalizedWebsite != null;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderSlate,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Contact $title',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Reach out directly to the artisan for custom inquiries and workshop visits.',
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                if (hasPhone)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.primarySubtle,
                      child: Icon(Icons.phone, color: AppTheme.primaryNavy),
                    ),
                    title: Text(phone),
                    subtitle: const Text('Call or copy phone number'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Copy Phone',
                      onPressed: () {
                        Navigator.pop(ctx);
                        copyToClipboard(context, phone, 'Phone number');
                      },
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      launchPhoneCall(context, phone);
                    },
                  ),
                if (chatLink != null)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFDCFCE7),
                      child: Icon(Icons.chat, color: Color(0xFF16A34A)),
                    ),
                    title: const Text('WhatsApp'),
                    subtitle: Text(whatsappNumber ?? chatLink),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Copy WhatsApp Link',
                      onPressed: () {
                        Navigator.pop(ctx);
                        copyToClipboard(context, chatLink, 'WhatsApp link');
                      },
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      launchWhatsApp(
                        context,
                        whatsappLink: chatLink,
                      );
                    },
                  ),
                if (hasEmail)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.primarySubtle,
                      child: Icon(Icons.email, color: AppTheme.primaryNavy),
                    ),
                    title: Text(email),
                    subtitle: const Text('Email the artisan'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Copy Email',
                      onPressed: () {
                        Navigator.pop(ctx);
                        copyToClipboard(context, email, 'Email address');
                      },
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      launchEmail(context, email, subject: 'Inquiry: $title');
                    },
                  ),
                if (hasWebsite)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.primarySubtle,
                      child: Icon(Icons.language, color: AppTheme.primaryNavy),
                    ),
                    title: Text(
                      normalizedWebsite,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: const Text('Visit website'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Copy Website',
                      onPressed: () {
                        Navigator.pop(ctx);
                        copyToClipboard(
                          context,
                          normalizedWebsite,
                          'Website link',
                        );
                      },
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      launchWebsite(context, normalizedWebsite);
                    },
                  ),
                if (!hasPhone && chatLink == null && !hasEmail && !hasWebsite)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Direct contact information is not currently provided for this artisan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Displays Directions Dialog with coordinates, copy address/coordinates, and maps link.
  static void showDirectionsModal(
    BuildContext context, {
    required String title,
    required double latitude,
    required double longitude,
    String? address,
    String? city,
    String? district,
  }) {
    final mapsUrl = buildGoogleMapsDirectionsUrl(latitude, longitude);
    final formattedAddress = formatWorkshopAddress(
      address: address,
      city: city,
      district: district,
    );
    final coordsText = formatCoordinates(latitude, longitude);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.location_on, color: AppTheme.accentOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (address != null && address.isNotEmpty) ...[
              Text(
                address,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (city != null && city.isNotEmpty) ...[
              Text(
                'City: $city',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              'Coordinates: ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        actions: [
          if (formattedAddress.isNotEmpty)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                copyToClipboard(context, formattedAddress, 'Workshop address');
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy Address'),
            ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              copyToClipboard(context, coordsText, 'Coordinates');
            },
            icon: const Icon(Icons.my_location, size: 16),
            label: const Text('Copy Coordinates'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              copyToClipboard(context, mapsUrl, 'Google Maps link');
            },
            icon: const Icon(Icons.map, size: 18),
            label: const Text('Copy Maps Link'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryNavy,
              foregroundColor: AppTheme.backgroundWhite,
            ),
          ),
        ],
      ),
    );
  }

  /// Displays public sharing dialog.
  static void showShareModal(
    BuildContext context, {
    required String title,
    required String shareUrl,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.share, color: AppTheme.primaryNavy),
            SizedBox(width: 8),
            Text(
              'Share Artisan Experience',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share "$title" with friends or fellow travelers:',
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primarySubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderSlate),
              ),
              child: SelectableText(
                shareUrl,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.primaryNavy,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              copyToClipboard(context, shareUrl, 'Share link');
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copy Link'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentOrange,
              foregroundColor: AppTheme.backgroundWhite,
            ),
          ),
        ],
      ),
    );
  }

  /// Displays Share Dialog for a specific product.
  static void showProductShareModal(
    BuildContext context, {
    required String productTitle,
    required int productId,
    required String workshopTitle,
  }) {
    final shareUrl = buildPublicShareUrl('product', productId);
    showShareModal(
      context,
      title: '$productTitle by $workshopTitle',
      shareUrl: shareUrl,
    );
  }
}
