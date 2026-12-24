// World time. All zone data is inside the app, so it works in airplane mode.
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Well-known places that are not zone names themselves.
const Map<String, String> _places = <String, String>{
  'London': 'Europe/London',
  'New York': 'America/New_York',
  'Dubai': 'Asia/Dubai',
  'Singapore': 'Asia/Singapore', //
  'Sydney': 'Australia/Sydney',
  'Tokyo': 'Asia/Tokyo',
  'Toronto': 'America/Toronto',
  'Paris': 'Europe/Paris',
  'Mumbai': 'Asia/Kolkata',
  'Delhi': 'Asia/Kolkata',
  'India': 'Asia/Kolkata',
  'Bengaluru': 'Asia/Kolkata', //
  'Patna': 'Asia/Kolkata',
  'Makkah': 'Asia/Riyadh',
  'Madinah': 'Asia/Riyadh',
  'Jeddah': 'Asia/Riyadh',
  'Abu Dhabi': 'Asia/Dubai',
  'Sharjah': 'Asia/Dubai',
  'Doha': 'Asia/Qatar',
  'Muscat, Oman': 'Asia/Muscat',
  'San Francisco': 'America/Los_Angeles',
  'Seattle': 'America/Los_Angeles',
  'Las Vegas': 'America/Los_Angeles',
  'Silicon Valley': 'America/Los_Angeles',
  'Dallas': 'America/Chicago',
  'Houston': 'America/Chicago',
  'Austin': 'America/Chicago',
  'Washington DC': 'America/New_York',
  'Boston': 'America/New_York',
  'Atlanta': 'America/New_York',
  'Miami': 'America/New_York',
  'Montreal': 'America/Toronto',
  'Ottawa': 'America/Toronto',
  'Calgary': 'America/Edmonton',
  'Beijing': 'Asia/Shanghai',
  'Shenzhen': 'Asia/Shanghai',
  'Osaka': 'Asia/Tokyo',
  'Hanoi': 'Asia/Ho_Chi_Minh',
  'Islamabad': 'Asia/Karachi',
  'Lahore': 'Asia/Karachi',
  'Bali': 'Asia/Makassar',
  'Canberra': 'Australia/Sydney',
  'Wellington': 'Pacific/Auckland',
  'Edinburgh': 'Europe/London',
  'Manchester': 'Europe/London',
  'Birmingham': 'Europe/London',
  'Munich': 'Europe/Berlin',
  'Frankfurt': 'Europe/Berlin',
  'Geneva': 'Europe/Zurich',
  'Barcelona': 'Europe/Madrid',
  'Milan': 'Europe/Rome',
  'Cape Town': 'Africa/Johannesburg',
  'Rio de Janeiro': 'America/Sao_Paulo',
  'St Petersburg': 'Europe/Moscow',
  'Ankara': 'Europe/Istanbul',
};

class Place {
  final String name, zone;
  const Place(this.name, this.zone);
  tz.Location get location => tz.getLocation(zone);
  @override
  bool operator ==(Object other) =>
      other is Place && other.name == name && other.zone == zone;
  @override
  int get hashCode => Object.hash(name, zone);
}

String cityOf(String zone) => zone.split('/').last.replaceAll('_', ' ');

/// India has one time, so naming it after one city would look wrong.
String hereName() =>
    tz.local.name == 'Asia/Kolkata' || tz.local.name == 'Asia/Calcutta'
    ? 'India'
    : cityOf(tz.local.name);

late final List<Place> allPlaces;

void initZones(String? device) {
  tzdata.initializeTimeZones();
  final Iterable<String> ids = tz.timeZoneDatabase.locations.keys;
  int byName(Place a, Place b) => a.name.compareTo(b.name);
  final RegExp region = RegExp(
    '^(Africa|America|Antarctica|Asia|Atlantic|Australia|Europe|Indian|Pacific)/',
  );
  allPlaces = <Place>[
    // Well-known places first, then every zone in the world.
    ...<Place>[
      for (final MapEntry<String, String> e in _places.entries)
        Place(e.key, e.value),
    ]..sort(byName),
    const Place('UTC', 'UTC'),
    ...<Place>[
      for (final String z in ids)
        if (region.hasMatch(z) &&
            cityOf(z) != cityOf(z).toUpperCase() &&
            !_places.containsKey(cityOf(z)))
          Place(cityOf(z), z),
    ]..sort(byName),
  ];
  tz.setLocalLocation(tz.getLocation(guessZone(device)));
}

bool _known(String z) => tz.timeZoneDatabase.locations.containsKey(z);

/// The phone's zone name, or the best match for its clock offsets.
String guessZone(String? device) {
  if (device != null && _known(device)) return device;
  final int y = DateTime.now().year;
  final Duration a = DateTime(y).timeZoneOffset,
      b = DateTime(y, 7).timeZoneOffset;
  bool fits(String z) {
    final tz.Location l = tz.getLocation(z);
    return tz.TZDateTime(l, y).timeZoneOffset == a &&
        tz.TZDateTime(l, y, 7).timeZoneOffset == b;
  }

  for (final String z in <String>[
    'Asia/Kolkata',
    'Asia/Dubai',
    'Europe/London',
    'America/New_York',
    'America/Los_Angeles',
    'Asia/Singapore', //
    ...tz.timeZoneDatabase.locations.keys,
  ]) {
    if (_known(z) && fits(z)) return z;
  }
  return 'UTC';
}

String offsetText(Duration d) {
  final int m = d.inMinutes.abs();
  return 'UTC${d.isNegative ? '-' : '+'}${m ~/ 60}${m % 60 == 0 ? '' : ':${(m % 60).toString().padLeft(2, '0')}'}';
}

/// "3 h 30 min behind" compared with [here].
String gapText(Duration there, Duration here) {
  final int m = there.inMinutes - here.inMinutes;
  if (m == 0) return 'same time';
  final int a = m.abs();
  return '${a >= 60 ? '${a ~/ 60} h' : ''}${a >= 60 && a % 60 > 0 ? ' ' : ''}${a % 60 > 0 ? '${a % 60} min' : ''} ${m > 0 ? 'ahead' : 'behind'}';
}

/// How well an hour suits a call: 2 office hours, 1 awake, 0 asleep.
int comfort(int hour) => hour >= 9 && hour < 18
    ? 2
    : hour >= 7 && hour < 22
    ? 1
    : 0;
