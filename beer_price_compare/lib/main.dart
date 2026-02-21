import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

void main() {
  runApp(const BeerPriceApp());
}

class BeerPriceApp extends StatelessWidget {
  const BeerPriceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'השוואת מחירי בירה',
      locale: const Locale('he'),
      supportedLocales: const [Locale('he'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
        useMaterial3: true,
      ),
      home: const BeerPriceHomePage(),
    );
  }
}

class BeerPriceHomePage extends StatefulWidget {
  const BeerPriceHomePage({super.key});

  @override
  State<BeerPriceHomePage> createState() => _BeerPriceHomePageState();
}

class _BeerPriceHomePageState extends State<BeerPriceHomePage> {
  static const _cities = <String>[
    'תל אביב',
    'ירושלים',
    'חיפה',
    'נתניה',
    'ראשון לציון',
    'פתח תקווה',
    'באר שבע',
    'אשדוד',
    'רחובות',
    'רעננה',
  ];

  static const _beerOptions = <BeerOption>[
    BeerOption(label: 'גולדסטאר', searchTerm: 'גולדסטאר'),
    BeerOption(label: 'טובורג', searchTerm: 'טובורג'),
    BeerOption(label: 'קרלסברג', searchTerm: 'קרלסברג'),
    BeerOption(label: 'מכבי', searchTerm: 'מכבי'),
    BeerOption(label: 'הייניקן', searchTerm: 'הייניקן'),
    BeerOption(label: 'גינס', searchTerm: 'גינס'),
    BeerOption(label: 'קורונה', searchTerm: 'קורונה'),
    BeerOption(label: 'סטלה ארטואה', searchTerm: 'סטלה ארטואה'),
    BeerOption(label: 'לף', searchTerm: 'לף'),
    BeerOption(label: 'הוגרדן', searchTerm: 'הוגרדן'),
    BeerOption(label: 'קרוננבורג 1664', searchTerm: 'קרוננבורג'),
    BeerOption(label: 'באדוויזר', searchTerm: 'באדוויזר'),
    BeerOption(label: 'ויינשטפן', searchTerm: 'ויינשטפן'),
    BeerOption(label: 'בקס', searchTerm: 'בקס'),
    BeerOption(label: 'בלו מון', searchTerm: 'בלו מון'),
    BeerOption(label: 'סמואל אדמס', searchTerm: 'סמואל אדמס'),
    BeerOption(label: 'אלכסנדר', searchTerm: 'אלכסנדר'),
    BeerOption(label: 'מלכה', searchTerm: 'מלכה'),
    BeerOption(label: 'שפירא', searchTerm: 'שפירא'),
    BeerOption(label: 'נגב', searchTerm: 'נגב'),
    BeerOption(label: 'בירה בזלת', searchTerm: 'בזלת'),
    BeerOption(label: "ג'מס", searchTerm: "ג'מס"),
  ];

  static const _packageOptions = <BeerPackageOption>[
    BeerPackageOption(
      label: 'שישייה בקבוק שליש (6x330 מ"ל)',
      type: BeerPackageType.sixPack330,
    ),
    BeerPackageOption(
      label: 'בקבוק שליש (330 מ"ל)',
      type: BeerPackageType.bottle330,
    ),
    BeerPackageOption(
      label: 'בקבוק חצי (500 מ"ל)',
      type: BeerPackageType.bottle500,
    ),
  ];

  static const _searchModeOptions = <SearchModeOption>[
    SearchModeOption(mode: SearchMode.city, label: 'לפי עיר'),
    SearchModeOption(mode: SearchMode.nearby, label: 'קרוב אליי'),
  ];

  static const _radiusOptions = <NearbyRadiusOption>[
    NearbyRadiusOption(label: '10 ק"מ', kilometers: 10),
    NearbyRadiusOption(label: '20 ק"מ', kilometers: 20),
  ];

  static const _cityCenters = <String, _GeoPoint>{
    'תל אביב': _GeoPoint(latitude: 32.0853, longitude: 34.7818),
    'ירושלים': _GeoPoint(latitude: 31.7683, longitude: 35.2137),
    'חיפה': _GeoPoint(latitude: 32.7940, longitude: 34.9896),
    'נתניה': _GeoPoint(latitude: 32.3215, longitude: 34.8532),
    'ראשון לציון': _GeoPoint(latitude: 31.9710, longitude: 34.7894),
    'פתח תקווה': _GeoPoint(latitude: 32.0840, longitude: 34.8878),
    'באר שבע': _GeoPoint(latitude: 31.2520, longitude: 34.7915),
    'אשדוד': _GeoPoint(latitude: 31.8014, longitude: 34.6435),
    'רחובות': _GeoPoint(latitude: 31.8940, longitude: 34.8113),
    'רעננה': _GeoPoint(latitude: 32.1848, longitude: 34.8713),
  };

  final OfficialRetailRepository _repository = OfficialRetailRepository(
    http.Client(),
  );
  final Map<String, _GeoPoint?> _storeLocationCache = <String, _GeoPoint?>{};

  SearchModeOption _selectedSearchMode = _searchModeOptions.first;
  String _selectedCity = _cities.first;
  NearbyRadiusOption _selectedRadius = _radiusOptions.first;
  BeerOption _selectedBeer = _beerOptions.first;
  BeerPackageOption _selectedPackage = _packageOptions.first;
  PriceComparisonResult? _result;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _repository.close();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = _selectedSearchMode.mode == SearchMode.city
          ? await _repository.compareBeerPrices(
              cityName: _selectedCity,
              beerSearchTerm: _selectedBeer.searchTerm,
              packageOption: _selectedPackage,
            )
          : await _searchNearby();
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _result = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _resetFilters() {
    setState(() {
      _selectedSearchMode = _searchModeOptions.first;
      _selectedCity = _cities.first;
      _selectedRadius = _radiusOptions.first;
      _selectedBeer = _beerOptions.first;
      _selectedPackage = _packageOptions.first;
      _result = null;
      _error = null;
      _storeLocationCache.clear();
    });
  }

  Future<PriceComparisonResult> _searchNearby() async {
    final position = await _resolveCurrentPosition();
    final cityHint = await _resolveNearbyCityName(position);
    final baseResult = await _repository.compareBeerPrices(
      cityName: cityHint,
      beerSearchTerm: _selectedBeer.searchTerm,
      packageOption: _selectedPackage,
    );

    final nearbyPrices = await _filterPricesByRadius(
      prices: baseResult.prices,
      userPosition: _GeoPoint(
        latitude: position.latitude,
        longitude: position.longitude,
      ),
      cityHint: cityHint,
      radiusKm: _selectedRadius.kilometers,
    );
    if (nearbyPrices.isEmpty) {
      throw Exception(
        'לא נמצאו חנויות בטווח ${_selectedRadius.label} מהמיקום שלך',
      );
    }

    nearbyPrices.sort((a, b) => a.price.compareTo(b.price));
    return PriceComparisonResult(
      cityName: 'קרוב אליי (${_selectedRadius.label}, סביב $cityHint)',
      productName: baseResult.productName,
      packageLabel: baseResult.packageLabel,
      prices: nearbyPrices,
    );
  }

  Future<Position> _resolveCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('שירותי המיקום כבויים. יש להפעיל GPS ולנסות שוב.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw Exception('לא ניתנה הרשאת מיקום.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'הרשאת מיקום חסומה. יש לאפשר הרשאה בהגדרות המכשיר.',
      );
    }

    return Geolocator.getCurrentPosition();
  }

  Future<String> _resolveNearbyCityName(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final rawCandidates = <String?>[
          place.locality,
          place.subAdministrativeArea,
          place.administrativeArea,
        ];
        for (final candidate in rawCandidates) {
          final value = candidate?.trim() ?? '';
          if (value.isEmpty) {
            continue;
          }
          final normalizedCandidate = _normalize(value);
          for (final city in _cities) {
            final normalizedCity = _normalize(city);
            if (normalizedCity.contains(normalizedCandidate) ||
                normalizedCandidate.contains(normalizedCity)) {
              return city;
            }
          }
        }
      }
    } catch (_) {}

    return _nearestSupportedCity(
      _GeoPoint(latitude: position.latitude, longitude: position.longitude),
    );
  }

  Future<List<StorePrice>> _filterPricesByRadius({
    required List<StorePrice> prices,
    required _GeoPoint userPosition,
    required String cityHint,
    required double radiusKm,
  }) async {
    final filtered = <StorePrice>[];
    for (final entry in prices) {
      final storeLocation = await _resolveStoreLocation(
        entry: entry,
        cityHint: cityHint,
      );
      if (storeLocation == null) {
        continue;
      }

      final distanceMeters = Geolocator.distanceBetween(
        userPosition.latitude,
        userPosition.longitude,
        storeLocation.latitude,
        storeLocation.longitude,
      );
      final distanceKm = distanceMeters / 1000;
      if (distanceKm <= radiusKm) {
        filtered.add(entry.withDistanceKm(distanceKm));
      }
    }
    return filtered;
  }

  Future<_GeoPoint?> _resolveStoreLocation({
    required StorePrice entry,
    required String cityHint,
  }) async {
    final cacheKey =
        '${entry.chainName}|${entry.storeName}|${entry.address}|$cityHint';
    if (_storeLocationCache.containsKey(cacheKey)) {
      return _storeLocationCache[cacheKey];
    }

    final cleanAddress = entry.address
        .replaceFirst(RegExp(r'^\d+\s*-\s*'), '')
        .trim();
    final queryCandidates = <String>[
      if (cleanAddress.isNotEmpty && !_normalize(cleanAddress).contains('unknown'))
        '$cleanAddress, $cityHint, ישראל',
      if (entry.storeName.trim().isNotEmpty && cleanAddress.isNotEmpty)
        '${entry.storeName}, $cleanAddress, $cityHint, ישראל',
      if (entry.storeName.trim().isNotEmpty)
        '${entry.storeName}, $cityHint, ישראל',
    ];

    for (final query in queryCandidates.toSet()) {
      try {
        final locations = await locationFromAddress(query);
        if (locations.isEmpty) {
          continue;
        }
        final location = locations.first;
        final geoPoint = _GeoPoint(
          latitude: location.latitude,
          longitude: location.longitude,
        );
        _storeLocationCache[cacheKey] = geoPoint;
        return geoPoint;
      } catch (_) {}
    }

    _storeLocationCache[cacheKey] = null;
    return null;
  }

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp("[\"'.,-]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _nearestSupportedCity(_GeoPoint point) {
    var nearestCity = _cities.first;
    var nearestDistance = double.infinity;
    for (final entry in _cityCenters.entries) {
      final distance = Geolocator.distanceBetween(
        point.latitude,
        point.longitude,
        entry.value.latitude,
        entry.value.longitude,
      );
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestCity = entry.key;
      }
    }
    return nearestCity;
  }

  @override
  Widget build(BuildContext context) {
    final topOffset = MediaQuery.of(context).size.height * 0.05;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16 + topOffset, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            DropdownButtonFormField<SearchModeOption>(
              initialValue: _selectedSearchMode,
              decoration: const InputDecoration(
                labelText: 'אופן חיפוש',
                border: OutlineInputBorder(),
              ),
              items: _searchModeOptions
                  .map(
                    (modeOption) => DropdownMenuItem<SearchModeOption>(
                      value: modeOption,
                      child: Text(modeOption.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedSearchMode = value;
                });
              },
            ),
            const SizedBox(height: 12),
            if (_selectedSearchMode.mode == SearchMode.city)
              DropdownButtonFormField<String>(
                initialValue: _selectedCity,
                decoration: const InputDecoration(
                  labelText: 'עיר',
                  border: OutlineInputBorder(),
                ),
                items: _cities
                    .map(
                      (city) => DropdownMenuItem<String>(
                        value: city,
                        child: Text(city),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() {
                    _selectedCity = value;
                  });
                },
              ),
            if (_selectedSearchMode.mode == SearchMode.nearby)
              DropdownButtonFormField<NearbyRadiusOption>(
                initialValue: _selectedRadius,
                decoration: const InputDecoration(
                  labelText: 'טווח קרוב אליי',
                  border: OutlineInputBorder(),
                ),
                items: _radiusOptions
                    .map(
                      (radius) => DropdownMenuItem<NearbyRadiusOption>(
                        value: radius,
                        child: Text(radius.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() {
                    _selectedRadius = value;
                  });
                },
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<BeerOption>(
              initialValue: _selectedBeer,
              decoration: const InputDecoration(
                labelText: 'סוג בירה',
                border: OutlineInputBorder(),
              ),
              items: _beerOptions
                  .map(
                    (beer) => DropdownMenuItem<BeerOption>(
                      value: beer,
                      child: Text(beer.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedBeer = value;
                });
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<BeerPackageOption>(
              initialValue: _selectedPackage,
              decoration: const InputDecoration(
                labelText: 'סוג אריזה',
                border: OutlineInputBorder(),
              ),
              items: _packageOptions
                  .map(
                    (pack) => DropdownMenuItem<BeerPackageOption>(
                      value: pack,
                      child: Text(pack.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedPackage = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _search,
                    icon: const Icon(Icons.search),
                    label: const Text('השווה מחירים'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _resetFilters,
                  icon: const Icon(Icons.refresh),
                  label: const Text('איפוס'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildContent()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Card(
          color: Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        ),
      );
    }

    if (_result == null) {
      return const Center(
        child: Text(
          'עדיין לא בוצע חיפוש',
          style: TextStyle(fontSize: 16, color: Colors.black54),
        ),
      );
    }

    final spreadMetrics = PriceSpreadMetrics.fromPrices(_result!.prices);
    return ListView.separated(
      itemCount: _result!.prices.length + 1,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == 0) {
          return PriceSpreadSummaryCard(metrics: spreadMetrics);
        }

        final entry = _result!.prices[index - 1];
        return Card(
          child: ListTile(
            title: Text(entry.storeName),
            subtitle: Text(
              '${entry.chainName}\n${entry.address}'
              '${entry.distanceKm == null ? '' : '\nמרחק: ${entry.distanceKm!.toStringAsFixed(1)} ק"מ'}',
            ),
            isThreeLine: entry.distanceKm != null,
            trailing: Text(
              '₪${entry.price.toStringAsFixed(2)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        );
      },
    );
  }
}

class OfficialRetailRepository {
  OfficialRetailRepository(this._client) {
    _sources = <_RetailSource>[
      _ShufersalSource(client: _client, chainName: 'שופרסל (API רשמי)'),
      _CerberusSource(
        client: _client,
        chainName: 'רמי לוי (API רשמי)',
        chainId: '7290058140886',
        username: 'RamiLevi',
      ),
      _CerberusSource(
        client: _client,
        chainName: 'יוחננוף (API רשמי)',
        chainId: '7290803800003',
        username: 'yohananof',
      ),
      _CerberusSource(
        client: _client,
        chainName: 'אושר עד (API רשמי)',
        chainId: '7290103152017',
        username: 'osherad',
      ),
      _CerberusSource(
        client: _client,
        chainName: 'טיב טעם (API רשמי)',
        chainId: '7290873255550',
        username: 'TivTaam',
      ),
      _CerberusSource(
        client: _client,
        chainName: 'קשת טעמים (API רשמי)',
        chainId: '7290785400000',
        username: 'Keshet',
      ),
    ];
  }

  final http.Client _client;
  late final List<_RetailSource> _sources;

  void close() {
    _client.close();
  }

  Future<PriceComparisonResult> compareBeerPrices({
    required String cityName,
    required String beerSearchTerm,
    required BeerPackageOption packageOption,
  }) async {
    final sourceResults = await Future.wait(
      _sources.map(
        (source) async {
          try {
            return await source.findPrices(
              cityName: cityName,
              beerSearchTerm: beerSearchTerm,
              packageType: packageOption.type,
            );
          } catch (_) {
            return const <StorePrice>[];
          }
        },
      ),
    );

    final prices = sourceResults.expand((entries) => entries).toList();
    if (prices.isEmpty) {
      throw Exception('לא נמצאו מחירי בירה מתאימים בעיר $cityName');
    }

    prices.sort((a, b) => a.price.compareTo(b.price));
    return PriceComparisonResult(
      cityName: cityName,
      productName: beerSearchTerm,
      packageLabel: packageOption.label,
      prices: prices,
    );
  }

  static String _decodeXmlContent({
    required List<int> bytes,
    required String downloadUrl,
  }) {
    var payload = bytes;
    try {
      if (downloadUrl.contains('.gz')) {
        payload = gzip.decode(bytes);
      }
    } catch (_) {}

    if (payload.length >= 2 && payload[0] == 0xFF && payload[1] == 0xFE) {
      return _decodeUtf16(payload.sublist(2), bigEndian: false);
    }
    if (payload.length >= 2 && payload[0] == 0xFE && payload[1] == 0xFF) {
      return _decodeUtf16(payload.sublist(2), bigEndian: true);
    }

    return utf8.decode(payload, allowMalformed: true);
  }

  static String _decodeUtf16(List<int> bytes, {required bool bigEndian}) {
    final length = bytes.length ~/ 2;
    final codeUnits = Uint16List(length);
    for (var i = 0; i < length; i++) {
      final offset = i * 2;
      final first = bytes[offset];
      final second = bytes[offset + 1];
      codeUnits[i] = bigEndian ? (first << 8) | second : first | (second << 8);
    }
    return String.fromCharCodes(codeUnits);
  }

  static String? _xmlText(XmlElement parent, String tagName) {
    return parent.getElement(tagName)?.innerText.trim();
  }

  static String _cleanText(String text) {
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _normalizeForSearch(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp("[\"'.,-]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _isSameCity(String branchName, String cityName) {
    final branch = _normalizeForSearch(branchName);
    final city = _normalizeForSearch(cityName);
    return branch.contains(city);
  }

  static String _normalizeStoreId(String value) {
    final normalized = value.trim().replaceFirst(RegExp(r'^0+'), '');
    return normalized.isEmpty ? '0' : normalized;
  }

  static String? extractStoreIdFromPriceFullFileName(String fileName) {
    final prefix = RegExp(r'^PriceFull\d+-');
    if (!prefix.hasMatch(fileName)) {
      return null;
    }
    final remainder = fileName.replaceFirst(prefix, '');
    final parts = remainder.split('-');
    if (parts.isEmpty) {
      return null;
    }

    if (parts.length >= 2 &&
        RegExp(r'^\d+$').hasMatch(parts[0]) &&
        RegExp(r'^\d+$').hasMatch(parts[1]) &&
        parts[0].length <= 3 &&
        parts[1].length <= 4) {
      return _normalizeStoreId(parts[1]);
    }

    if (RegExp(r'^\d+$').hasMatch(parts[0])) {
      return _normalizeStoreId(parts[0]);
    }

    return null;
  }

  static bool _matchesBeer(String text, String beerSearchTerm) {
    final normalizedName = _normalizeForSearch(text);
    final normalizedBeer = _normalizeForSearch(beerSearchTerm);
    if (normalizedName.contains(normalizedBeer)) {
      return true;
    }

    final tokens = normalizedBeer
        .split(' ')
        .where((token) => token.trim().length >= 2)
        .toList();
    return tokens.any(normalizedName.contains);
  }

  static double? _bestMatchingPrice({
    required XmlDocument xmlDocument,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  }) {
    double? bestPrice;
    for (final item in xmlDocument.findAllElements('Item')) {
      final itemName = _xmlText(item, 'ItemName') ?? '';
      final manufacturerDescription =
          _xmlText(item, 'ManufacturerItemDescription') ?? '';
      final searchableText = '$itemName $manufacturerDescription';

      if (!_matchesBeer(searchableText, beerSearchTerm)) {
        continue;
      }

      final packageMatch = matchesPackageMetadata(
        packageType: packageType,
        itemName: itemName,
        manufacturerDescription: manufacturerDescription,
        quantityRaw: _xmlText(item, 'Quantity'),
        unitQty: _xmlText(item, 'UnitQty') ?? '',
        unitOfMeasure: _xmlText(item, 'UnitOfMeasure') ?? '',
      );
      if (!packageMatch) {
        continue;
      }

      final price = double.tryParse(_xmlText(item, 'ItemPrice') ?? '');
      if (price == null) {
        continue;
      }

      if (bestPrice == null || price < bestPrice) {
        bestPrice = price;
      }
    }
    return bestPrice;
  }

  static bool matchesPackageMetadata({
    required BeerPackageType packageType,
    required String itemName,
    required String manufacturerDescription,
    required String? quantityRaw,
    required String unitQty,
    required String unitOfMeasure,
  }) {
    final normalized = _normalizeForSearch('$itemName $manufacturerDescription');
    final quantityMl = _quantityToMl(
      quantityRaw: quantityRaw,
      unitQty: unitQty,
      unitOfMeasure: unitOfMeasure,
    );
    final hasSixPackHint =
        RegExp(r'6\s*\*\s*330').hasMatch(normalized) ||
        RegExp(r'330\s*\*\s*6').hasMatch(normalized) ||
        RegExp(r'(^|[^0-9])6([^0-9]|$)').hasMatch(normalized) ||
        normalized.contains('שיש');
    final canHint = normalized.contains('פח');
    final bottleHint =
        normalized.contains('בקבוק') ||
        normalized.contains('בק.חוזר') ||
        normalized.contains('בק') ||
        normalized.contains('חוזר');

    switch (packageType) {
      case BeerPackageType.sixPack330:
        final volumeLooksLikeSixPack =
            quantityMl != null && quantityMl >= 1750 && quantityMl <= 2200;
        final has330 = normalized.contains('330') || volumeLooksLikeSixPack;
        if (canHint && !bottleHint) {
          return false;
        }
        return volumeLooksLikeSixPack || (has330 && hasSixPackHint);

      case BeerPackageType.bottle330:
        final volumeLooksLikeBottle =
            quantityMl != null && quantityMl >= 280 && quantityMl <= 380;
        final has330 = normalized.contains('330') || volumeLooksLikeBottle;
        return has330 &&
            !canHint &&
            !hasSixPackHint &&
            (bottleHint || volumeLooksLikeBottle);

      case BeerPackageType.bottle500:
        final volumeLooksLikeBottle =
            quantityMl != null && quantityMl >= 430 && quantityMl <= 560;
        final has500 = normalized.contains('500') || volumeLooksLikeBottle;
        return has500 &&
            !canHint &&
            !hasSixPackHint &&
            (bottleHint || volumeLooksLikeBottle);
    }
  }

  static double? _quantityToMl({
    required String? quantityRaw,
    required String unitQty,
    required String unitOfMeasure,
  }) {
    final quantity = double.tryParse(quantityRaw ?? '');
    if (quantity == null) {
      return null;
    }

    final normalizedUnitQty = _normalizeForSearch(unitQty);
    final normalizedMeasure = _normalizeForSearch(unitOfMeasure);

    if (normalizedUnitQty.contains('מיליל') ||
        normalizedUnitQty.contains('ml') ||
        normalizedUnitQty == 'מל') {
      return quantity;
    }
    if (normalizedUnitQty.contains('ליטר') ||
        normalizedUnitQty.contains('liter')) {
      return quantity * 1000;
    }
    if ((normalizedMeasure.contains('100') &&
            (normalizedMeasure.contains('מל') ||
                normalizedMeasure.contains('ml'))) &&
        quantity > 0) {
      return quantity * 100;
    }
    if (normalizedMeasure.contains('ליטר') || normalizedMeasure.contains('liter')) {
      return quantity * 1000;
    }

    return null;
  }
}

abstract class _RetailSource {
  Future<List<StorePrice>> findPrices({
    required String cityName,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  });
}

class _ShufersalSource implements _RetailSource {
  _ShufersalSource({required http.Client client, required String chainName})
    : _client = client,
      _chainName = chainName;

  final http.Client _client;
  final String _chainName;

  static const _host = 'prices.shufersal.co.il';
  static const _maxIndexPages = 40;

  @override
  Future<List<StorePrice>> findPrices({
    required String cityName,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  }) async {
    final storeFiles = await _loadPriceFullFilesForCity(cityName);
    if (storeFiles.isEmpty) {
      return const <StorePrice>[];
    }

    final matches = await Future.wait(
      storeFiles.map(
        (file) => _findMatchingPriceInStore(
          file: file,
          beerSearchTerm: beerSearchTerm,
          packageType: packageType,
        ),
      ),
    );
    return matches.whereType<StorePrice>().toList();
  }

  Future<List<_StorePriceFile>> _loadPriceFullFilesForCity(String cityName) async {
    final firstPageHtml = await _fetchPriceFullIndexPage(1);
    final lastPage = _extractLastPage(firstPageHtml);

    final allPagesHtml = <String>[firstPageHtml];
    if (lastPage > 1) {
      final morePages = await Future.wait(
        List.generate(
          lastPage - 1,
          (index) => _fetchPriceFullIndexPage(index + 2),
        ),
      );
      allPagesHtml.addAll(morePages);
    }

    final filesByStore = <String, _StorePriceFile>{};
    for (final pageHtml in allPagesHtml) {
      final document = html_parser.parse(pageHtml);
      for (final row in document.querySelectorAll('table.webgrid tbody tr')) {
        final cells = row.querySelectorAll('td');
        if (cells.length < 7) {
          continue;
        }

        final branchAddress = OfficialRetailRepository._cleanText(cells[5].text);
        if (!OfficialRetailRepository._isSameCity(branchAddress, cityName)) {
          continue;
        }

        final downloadLink = cells[0]
            .querySelector('a')
            ?.attributes['href']
            ?.replaceAll('&amp;', '&');
        if (downloadLink == null || downloadLink.isEmpty) {
          continue;
        }

        final fileName = OfficialRetailRepository._cleanText(cells[6].text);
        final storeId =
            OfficialRetailRepository.extractStoreIdFromPriceFullFileName(fileName) ??
            branchAddress;
        final next = _StorePriceFile(
          storeId: storeId,
          fileName: fileName,
          storeName: branchAddress.replaceFirst(RegExp(r'^\d+\s*-\s*'), '').trim(),
          address: branchAddress,
          downloadUrl: downloadLink,
        );

        final current = filesByStore[storeId];
        if (current == null || next.fileName.compareTo(current.fileName) > 0) {
          filesByStore[storeId] = next;
        }
      }
    }

    return filesByStore.values.toList();
  }

  Future<StorePrice?> _findMatchingPriceInStore({
    required _StorePriceFile file,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  }) async {
    try {
      final response = await _client.get(Uri.parse(file.downloadUrl));
      if (response.statusCode != 200) {
        return null;
      }

      final xmlContent = OfficialRetailRepository._decodeXmlContent(
        bytes: response.bodyBytes,
        downloadUrl: file.downloadUrl,
      );
      final xmlDocument = XmlDocument.parse(xmlContent);
      final bestPrice = OfficialRetailRepository._bestMatchingPrice(
        xmlDocument: xmlDocument,
        beerSearchTerm: beerSearchTerm,
        packageType: packageType,
      );
      if (bestPrice == null) {
        return null;
      }

      return StorePrice(
        chainName: _chainName,
        storeName: file.storeName,
        address: file.address,
        price: bestPrice,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> _fetchPriceFullIndexPage(int page) async {
    final uri = Uri.https(_host, '/FileObject/UpdateCategory', {
      'catID': '2',
      'page': '$page',
      'storeId': '0',
    });
    final response = await _client.get(uri);
    if (response.statusCode != 200) {
      throw Exception('שגיאה בגישה ל-API הרשמי של המחירים');
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  int _extractLastPage(String htmlText) {
    final matches = RegExp(
      r'page=(\d+)&amp;storeId=0',
      caseSensitive: false,
    ).allMatches(htmlText);
    var maxPage = 1;
    for (final match in matches) {
      final value = int.tryParse(match.group(1) ?? '');
      if (value != null && value > maxPage) {
        maxPage = value;
      }
    }
    return maxPage.clamp(1, _maxIndexPages);
  }
}

class _CerberusSource implements _RetailSource {
  _CerberusSource({
    required http.Client client,
    required String chainName,
    required String chainId,
    required String username,
    String password = '',
    String host = 'url.publishedprices.co.il',
  }) : _client = client,
       _chainName = chainName,
       _chainId = chainId,
       _username = username,
       _password = password,
       _host = host;

  final http.Client _client;
  final String _chainName;
  final String _chainId;
  final String _username;
  final String _password;
  final String _host;

  static const _pageSize = 500;

  @override
  Future<List<StorePrice>> findPrices({
    required String cityName,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  }) async {
    try {
      final auth = await _authenticate();
      final storesById = await _loadStoresById(
        session: auth.session,
        csrfToken: auth.csrfToken,
      );
      final cityStores = storesById.values
          .where(
            (store) => OfficialRetailRepository._isSameCity(
              '${store.storeName} ${store.address}',
              cityName,
            ),
          )
          .toList();
      if (cityStores.isEmpty) {
        return const <StorePrice>[];
      }

      final latestPriceFilesByStore = await _loadLatestPriceFiles(
        session: auth.session,
        csrfToken: auth.csrfToken,
      );
      final candidates = <_StorePriceFile>[];
      for (final store in cityStores) {
        final fileName = latestPriceFilesByStore[store.storeId];
        if (fileName == null) {
          continue;
        }
        candidates.add(
          _StorePriceFile(
            storeId: store.storeId,
            fileName: fileName,
            storeName: store.storeName,
            address: store.address,
            downloadUrl: _fileDownloadUrl(fileName, host: _host).toString(),
          ),
        );
      }

      final matches = await Future.wait(
        candidates.map(
          (file) => _findMatchingPriceInStore(
            session: auth.session,
            file: file,
            beerSearchTerm: beerSearchTerm,
            packageType: packageType,
          ),
        ),
      );
      return matches.whereType<StorePrice>().toList();
    } catch (_) {
      return const <StorePrice>[];
    }
  }

  static Uri _fileDownloadUrl(String fileName, {required String host}) {
    return Uri.https(host, '/file/d/${Uri.encodeComponent(fileName)}');
  }

  Future<_CerberusAuth> _authenticate() async {
    final loginUri = Uri.https(_host, '/login');
    final loginPage = await _client.get(loginUri);
    if (loginPage.statusCode != 200) {
      throw Exception('שגיאה בגישה למקור נתוני מחירים רשמי');
    }
    final firstToken = _extractCsrfToken(loginPage.body);
    if (firstToken == null) {
      throw Exception('שגיאה בקבלת טוקן התחברות');
    }
    final initialSid = _extractCookieValue(
      loginPage.headers[HttpHeaders.setCookieHeader],
      'cftpSID',
    );
    if (initialSid == null) {
      throw Exception('שגיאת התחברות למקור נתוני מחירים');
    }

    final request = http.Request('POST', Uri.https(_host, '/login/user'))
      ..followRedirects = false
      ..headers[HttpHeaders.contentTypeHeader] =
          'application/x-www-form-urlencoded; charset=UTF-8'
      ..headers[HttpHeaders.cookieHeader] = 'cftpSID=$initialSid'
      ..bodyFields = {
        'username': _username,
        'password': _password,
        'Submit': 'Sign in',
        'csrftoken': firstToken,
      };
    final loginResponse = await http.Response.fromStream(await _client.send(request));
    final sid =
        _extractCookieValue(
          loginResponse.headers[HttpHeaders.setCookieHeader],
          'cftpSID',
        ) ??
        initialSid;
    final session = _PortalSession(_client, cookieHeader: 'cftpSID=$sid');
    final fileRequest = http.Request('GET', Uri.https(_host, '/file/d/'))
      ..followRedirects = false
      ..headers[HttpHeaders.cookieHeader] = 'cftpSID=$sid';
    final filePage = await http.Response.fromStream(await _client.send(fileRequest));
    if (filePage.statusCode != 200) {
      throw Exception('שגיאה בגישה לקבצי מחיר רשמיים');
    }

    final secondToken = _extractCsrfToken(filePage.body);
    if (secondToken == null) {
      throw Exception('שגיאה בקבלת טוקן לסריקת קבצים');
    }
    return _CerberusAuth(session: session, csrfToken: secondToken);
  }

  String? _extractCsrfToken(String html) {
    return RegExp(
      r'meta name="csrftoken" content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html)?.group(1);
  }

  String? _extractCookieValue(String? setCookieHeader, String cookieName) {
    if (setCookieHeader == null || setCookieHeader.isEmpty) {
      return null;
    }
    final match = RegExp('$cookieName=([^;]+)').firstMatch(setCookieHeader);
    return match?.group(1);
  }

  Future<Map<String, _StoreInfo>> _loadStoresById({
    required _PortalSession session,
    required String csrfToken,
  }) async {
    final rows = await _listDirectoryRows(
      session: session,
      csrfToken: csrfToken,
      searchQuery: 'Stores$_chainId',
    );
    if (rows.isEmpty) {
      return const <String, _StoreInfo>{};
    }

    final fileNames = rows
        .map((row) => '${row['name'] ?? ''}'.trim())
        .where((name) => name.startsWith('Stores$_chainId'))
        .toList()
      ..sort();
    if (fileNames.isEmpty) {
      return const <String, _StoreInfo>{};
    }

    final latestStoresFile = fileNames.last;
    final response = await session.get(
      _fileDownloadUrl(latestStoresFile, host: _host),
    );
    if (response.statusCode != 200) {
      return const <String, _StoreInfo>{};
    }

    final xmlContent = OfficialRetailRepository._decodeXmlContent(
      bytes: response.bodyBytes,
      downloadUrl: latestStoresFile,
    );
    final xmlDocument = XmlDocument.parse(xmlContent);
    final stores = <String, _StoreInfo>{};
    for (final store in xmlDocument.findAllElements('Store')) {
      final storeIdText = OfficialRetailRepository._xmlText(store, 'StoreID');
      if (storeIdText == null || storeIdText.isEmpty) {
        continue;
      }
      final storeId = OfficialRetailRepository._normalizeStoreId(storeIdText);
      final storeName = OfficialRetailRepository._xmlText(store, 'StoreName') ?? '';
      final address = OfficialRetailRepository._xmlText(store, 'Address') ?? '';
      stores[storeId] = _StoreInfo(
        storeId: storeId,
        storeName: OfficialRetailRepository._cleanText(storeName),
        address: OfficialRetailRepository._cleanText(address),
      );
    }
    return stores;
  }

  Future<Map<String, String>> _loadLatestPriceFiles({
    required _PortalSession session,
    required String csrfToken,
  }) async {
    final rows = await _listDirectoryRows(
      session: session,
      csrfToken: csrfToken,
      searchQuery: 'PriceFull$_chainId',
    );
    final byStore = <String, String>{};

    for (final row in rows) {
      final fileName = '${row['name'] ?? ''}'.trim();
      if (!fileName.startsWith('PriceFull$_chainId')) {
        continue;
      }
      final storeId = OfficialRetailRepository.extractStoreIdFromPriceFullFileName(
        fileName,
      );
      if (storeId == null) {
        continue;
      }
      final current = byStore[storeId];
      if (current == null || fileName.compareTo(current) > 0) {
        byStore[storeId] = fileName;
      }
    }
    return byStore;
  }

  Future<List<Map<String, dynamic>>> _listDirectoryRows({
    required _PortalSession session,
    required String csrfToken,
    required String searchQuery,
  }) async {
    final firstPage = await _queryDirectory(
      session: session,
      csrfToken: csrfToken,
      searchQuery: searchQuery,
      start: 0,
      length: _pageSize,
    );
    final rows = <Map<String, dynamic>>[...firstPage.rows];

    for (
      var start = rows.length;
      start < firstPage.totalRecords;
      start += _pageSize
    ) {
      final page = await _queryDirectory(
        session: session,
        csrfToken: csrfToken,
        searchQuery: searchQuery,
        start: start,
        length: _pageSize,
      );
      rows.addAll(page.rows);
    }
    return rows;
  }

  Future<_DirectoryPage> _queryDirectory({
    required _PortalSession session,
    required String csrfToken,
    required String searchQuery,
    required int start,
    required int length,
  }) async {
    final response = await session.postForm(
      Uri.https(_host, '/file/json/dir'),
      {
        'cd': '/',
        'csrftoken': csrfToken,
        'iDisplayStart': '$start',
        'iDisplayLength': '$length',
        'sSearch': searchQuery,
        'bRegex': 'false',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('שגיאה בשליפת רשימת קבצים מהרשת');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    final rows = <Map<String, dynamic>>[];
    final rowsRaw = map['aaData'] as List<dynamic>? ?? const <dynamic>[];
    for (final row in rowsRaw) {
      if (row is Map) {
        rows.add(row.map((key, value) => MapEntry('$key', value)));
      }
    }

    final total = int.tryParse(
      '${map['iTotalDisplayRecords'] ?? map['iTotalRecords'] ?? rows.length}',
    );
    return _DirectoryPage(
      totalRecords: total ?? rows.length,
      rows: rows,
    );
  }

  Future<StorePrice?> _findMatchingPriceInStore({
    required _PortalSession session,
    required _StorePriceFile file,
    required String beerSearchTerm,
    required BeerPackageType packageType,
  }) async {
    try {
      final response = await session.get(Uri.parse(file.downloadUrl));
      if (response.statusCode != 200) {
        return null;
      }

      final xmlContent = OfficialRetailRepository._decodeXmlContent(
        bytes: response.bodyBytes,
        downloadUrl: file.fileName,
      );
      final xmlDocument = XmlDocument.parse(xmlContent);
      final bestPrice = OfficialRetailRepository._bestMatchingPrice(
        xmlDocument: xmlDocument,
        beerSearchTerm: beerSearchTerm,
        packageType: packageType,
      );
      if (bestPrice == null) {
        return null;
      }

      return StorePrice(
        chainName: _chainName,
        storeName: file.storeName,
        address: file.address,
        price: bestPrice,
      );
    } catch (_) {
      return null;
    }
  }
}

class _PortalSession {
  const _PortalSession(this._client, {required this.cookieHeader});

  final http.Client _client;
  final String cookieHeader;

  Future<http.Response> get(Uri uri) {
    return _client.get(
      uri,
      headers: <String, String>{HttpHeaders.cookieHeader: cookieHeader},
    );
  }

  Future<http.Response> postForm(Uri uri, Map<String, String> fields) {
    return _client.post(
      uri,
      headers: <String, String>{
        HttpHeaders.cookieHeader: cookieHeader,
        HttpHeaders.contentTypeHeader:
            'application/x-www-form-urlencoded; charset=UTF-8',
      },
      body: fields,
    );
  }
}

class _CerberusAuth {
  const _CerberusAuth({required this.session, required this.csrfToken});

  final _PortalSession session;
  final String csrfToken;
}

class _DirectoryPage {
  const _DirectoryPage({required this.totalRecords, required this.rows});

  final int totalRecords;
  final List<Map<String, dynamic>> rows;
}

class _StoreInfo {
  const _StoreInfo({
    required this.storeId,
    required this.storeName,
    required this.address,
  });

  final String storeId;
  final String storeName;
  final String address;
}

class SearchModeOption {
  const SearchModeOption({required this.mode, required this.label});

  final SearchMode mode;
  final String label;
}

enum SearchMode { city, nearby }

class NearbyRadiusOption {
  const NearbyRadiusOption({required this.label, required this.kilometers});

  final String label;
  final double kilometers;
}

class _GeoPoint {
  const _GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class BeerOption {
  const BeerOption({required this.label, required this.searchTerm});

  final String label;
  final String searchTerm;
}

class BeerPackageOption {
  const BeerPackageOption({required this.label, required this.type});

  final String label;
  final BeerPackageType type;
}

enum BeerPackageType { sixPack330, bottle330, bottle500 }

class _StorePriceFile {
  const _StorePriceFile({
    required this.storeId,
    required this.fileName,
    required this.storeName,
    required this.address,
    required this.downloadUrl,
  });

  final String storeId;
  final String fileName;
  final String storeName;
  final String address;
  final String downloadUrl;
}

class PriceComparisonResult {
  const PriceComparisonResult({
    required this.cityName,
    required this.productName,
    required this.packageLabel,
    required this.prices,
  });

  final String cityName;
  final String productName;
  final String packageLabel;
  final List<StorePrice> prices;
}

class PriceSpreadMetrics {
  const PriceSpreadMetrics({
    required this.cheapest,
    required this.mostExpensive,
    required this.differencePercent,
  });

  final StorePrice cheapest;
  final StorePrice mostExpensive;
  final double differencePercent;

  static PriceSpreadMetrics fromPrices(List<StorePrice> prices) {
    if (prices.isEmpty) {
      throw ArgumentError('prices must not be empty');
    }

    var cheapest = prices.first;
    var mostExpensive = prices.first;
    for (final priceEntry in prices.skip(1)) {
      if (priceEntry.price < cheapest.price) {
        cheapest = priceEntry;
      }
      if (priceEntry.price > mostExpensive.price) {
        mostExpensive = priceEntry;
      }
    }

    final differencePercent = cheapest.price <= 0
        ? 0.0
        : ((mostExpensive.price - cheapest.price) / cheapest.price) * 100;
    return PriceSpreadMetrics(
      cheapest: cheapest,
      mostExpensive: mostExpensive,
      differencePercent: differencePercent,
    );
  }
}

class PriceSpreadSummaryCard extends StatelessWidget {
  const PriceSpreadSummaryCard({super.key, required this.metrics});

  final PriceSpreadMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'סיכום פער מחירים',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'הכי זול: ₪${metrics.cheapest.price.toStringAsFixed(2)} (${metrics.cheapest.storeName})',
            ),
            Text(
              'הכי יקר: ₪${metrics.mostExpensive.price.toStringAsFixed(2)} (${metrics.mostExpensive.storeName})',
            ),
            Text('פער: ${metrics.differencePercent.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }
}

class StorePrice {
  const StorePrice({
    required this.chainName,
    required this.storeName,
    required this.address,
    required this.price,
    this.distanceKm,
  });

  final String chainName;
  final String storeName;
  final String address;
  final double price;
  final double? distanceKm;

  StorePrice withDistanceKm(double value) {
    return StorePrice(
      chainName: chainName,
      storeName: storeName,
      address: address,
      price: price,
      distanceKm: value,
    );
  }
}
