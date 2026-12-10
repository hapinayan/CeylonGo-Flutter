class Destination {
  final String name;
  final String district;
  final String? locality;

  const Destination.district(this.name) : district = name, locality = null;
  const Destination.town(this.name, this.district) : locality = name;

  String get locationLabel => '$district District';
}

const popularDestinations = [
  Destination.district('Jaffna'),
  Destination.town('Ella', 'Badulla'),
  Destination.district('Kandy'),
];

const sriLankanDistricts = [
  'Ampara',
  'Anuradhapura',
  'Badulla',
  'Batticaloa',
  'Colombo',
  'Galle',
  'Gampaha',
  'Hambantota',
  'Jaffna',
  'Kalutara',
  'Kandy',
  'Kegalle',
  'Kilinochchi',
  'Kurunegala',
  'Mannar',
  'Matale',
  'Matara',
  'Monaragala',
  'Mullaitivu',
  'Nuwara Eliya',
  'Polonnaruwa',
  'Puttalam',
  'Ratnapura',
  'Trincomalee',
  'Vavuniya',
];

final destinations = [
  for (final district in sriLankanDistricts) Destination.district(district),
  ...popularDestinations.where((destination) => destination.locality != null),
]..sort((a, b) => a.name.compareTo(b.name));
