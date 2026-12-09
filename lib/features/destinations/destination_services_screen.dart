import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ceylongo_network_image.dart';
import '../artisan/screens/artisan_business_detail_screen.dart';
import '../categories/screens/activity_detail_screen.dart';
import '../categories/screens/homestay_detail_screen.dart';
import '../categories/screens/rental_detail_screen.dart';
import '../categories/screens/tour_guide_detail_screen.dart';
import 'destination.dart';
import 'destination_catalog.dart';
import 'destination_cover.dart';

class DestinationServicesScreen extends StatefulWidget {
  final Destination destination;
  final DestinationCatalog? catalog;

  const DestinationServicesScreen({
    super.key,
    required this.destination,
    this.catalog,
  });

  @override
  State<DestinationServicesScreen> createState() =>
      _DestinationServicesScreenState();
}

class _CatalogSection {
  final items = <int, DestinationListing>{};
  int? next = 0;
  bool loading = false;
  bool error = false;
}

class _DestinationServicesScreenState extends State<DestinationServicesScreen> {
  late final _catalog = widget.catalog ?? DestinationCatalog();
  final _sections = {
    for (final category in DestinationCategory.values)
      category: _CatalogSection(),
  };
  DestinationCategory? _selected;

  List<DestinationCategory> get _visible =>
      _selected == null ? DestinationCategory.values : [_selected!];

  @override
  void initState() {
    super.initState();
    _loadVisible();
  }

  void _loadVisible() {
    for (final category in _visible) {
      _load(category);
    }
  }

  Future<void> _load(DestinationCategory category) async {
    final section = _sections[category]!;
    final cursor = section.next;
    if (section.loading || cursor == null) return;
    setState(() {
      section.loading = true;
      section.error = false;
    });
    try {
      final page = await _catalog.load(widget.destination, category, cursor);
      if (!mounted) return;
      if (page.next == cursor) throw const FormatException('Repeated cursor');
      setState(() {
        for (final listing in page.items) {
          section.items[listing.id] = listing;
        }
        section.next = page.next;
      });
    } catch (_) {
      if (mounted) setState(() => section.error = true);
    } finally {
      if (mounted) setState(() => section.loading = false);
    }
  }

  void _openListing(DestinationCategory category, int id) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => switch (category) {
          DestinationCategory.homestays => HomestayDetailScreen(listingId: id),
          DestinationCategory.activities => ActivityDetailScreen(listingId: id),
          DestinationCategory.guides => TourGuideDetailScreen(listingId: id),
          DestinationCategory.rentals => RentalDetailScreen(vehicleId: id),
          DestinationCategory.artisans => ArtisanBusinessDetailScreen(
            listingId: id,
          ),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final destination = widget.destination;
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(title: const Text('Explore Local Services')),
      body: CustomScrollView(
        key: const Key('destination_services_scroll'),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverList.list(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 124,
                    child: DestinationCover(destination: destination),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  destination.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(destination.locationLabel),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final category in <DestinationCategory?>[
                      null,
                      ...DestinationCategory.values,
                    ])
                      ChoiceChip(
                        label: Text(category?.label ?? 'All'),
                        selected: category == _selected,
                        onSelected: (_) => setState(() => _selected = category),
                      ),
                  ],
                ),
              ],
            ),
          ),
          for (final category in _visible) ..._buildSection(context, category),
        ],
      ),
    );
  }

  List<Widget> _buildSection(
    BuildContext context,
    DestinationCategory category,
  ) {
    final section = _sections[category]!;
    final items = section.items.values.toList(growable: false);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Text(
            category.label,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.square(
                    dimension: 48,
                    child: CeylonGoNetworkImage(imageUrl: item.image),
                  ),
                ),
                title: Text(item.title),
                subtitle: item.locality.isEmpty ? null : Text(item.locality),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openListing(category, item.id),
              ),
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (section.loading)
                const LinearProgressIndicator()
              else if (section.error) ...[
                Text('Could not load ${category.label.toLowerCase()}.'),
                TextButton(
                  onPressed: () => _load(category),
                  child: const Text('Retry'),
                ),
              ] else ...[
                if (items.isEmpty)
                  Text(
                    section.next == null
                        ? 'No listings in ${widget.destination.name}.'
                        : 'No matches on this page.',
                  ),
                if (section.next != null)
                  TextButton(
                    onPressed: () => _load(category),
                    child: Text('Load more ${category.label.toLowerCase()}'),
                  ),
              ],
            ],
          ),
        ),
      ),
    ];
  }
}
