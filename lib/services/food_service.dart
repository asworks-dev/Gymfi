// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/keys.dart';
import '../data/offline_foods.dart';
import '../models/food_result.dart';
import '../models/json_helpers.dart';

/// Result of one global search: merged, de-duplicated rows plus what each
/// source returned. The search sheet shows [counts] and [failed] so a silently
/// broken database can no longer look like "that database has no food".
class FoodSearchReport {
  const FoodSearchReport({
    required this.results,
    required this.counts,
    required this.failed,
    this.unconfigured = const <String>[],
    this.pending = const <String>[],
    this.timings = const <String, int>{},
  });

  final List<FoodResult> results;
  final Map<String, int> counts;
  final List<String> failed;

  /// Sources with no key, so no request was made. They are not failures.
  final List<String> unconfigured;

  /// Sources that have not answered yet. A partial report can be shown while
  /// this list is not empty.
  final List<String> pending;

  /// Milliseconds each answered source took.
  final Map<String, int> timings;

  bool get isEmpty => results.isEmpty;

  bool get isComplete => pending.isEmpty;
}

/// The empty state after a search. A failed source is not "no matches", and a
/// source without a key is not a network failure.
String searchEmptyMessage(FoodSearchReport report) {
  if (report.results.isNotEmpty) return '';
  final List<String> lines = <String>[];
  if (report.failed.isNotEmpty) {
    lines.add(
      'COULD NOT REACH ${report.failed.join(', ').toUpperCase()}.'
      ' CHECK YOUR CONNECTION.',
    );
  }
  if (report.unconfigured.isNotEmpty) {
    final String names = report.unconfigured.join(', ').toUpperCase();
    lines.add(
      '$names ${report.unconfigured.length == 1 ? 'IS' : 'ARE'} OPTIONAL.'
      ' ADD A KEY IN SETTINGS → API KEYS.',
    );
  }
  final String noMatch = report.failed.isEmpty
      ? 'NO GLOBAL MATCH. TRY A DIFFERENT WORD, OR SAVE IT TO YOUR VAULT.'
      : 'NO RESULT FROM THE SOURCES THAT ANSWERED.';
  if (lines.isEmpty) return noMatch;
  return '${lines.join(' ')} $noMatch';
}

class _Source {
  const _Source(
    this.label,
    this.items, {
    this.ok = true,
    this.configured = true,
  });

  final String label;
  final List<FoodResult> items;
  final bool ok;

  /// False when no request was made because the source has no key.
  final bool configured;
}

class _CachedReport {
  const _CachedReport(this.report, this.at);

  final FoodSearchReport report;
  final DateTime at;
}

class _TimedSource {
  const _TimedSource(this.source, this.milliseconds);

  final _Source source;
  final int milliseconds;
}

class _ScoredFood {
  const _ScoredFood(this.item, this.score);

  final FoodResult item;
  final double score;
}

/// Queries all food databases in parallel:
/// - Open Food Facts (official Search-a-licious API, legacy search as fallback)
/// - USDA FoodData Central
/// - Spoonacular grocery products
///
/// The web app only had USDA + Open Food Facts and its legacy OFF endpoint is
/// now rate-limited (503), which is why searches often showed a single source.
class FoodService {
  FoodService({
    http.Client? client,
    Duration sourceTimeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client(),
       _timeout = sourceTimeout;

  final http.Client _client;
  final Duration _timeout;

  static const String _usdaEndpoint =
      'https://api.nal.usda.gov/fdc/v1/foods/search';
  static const String _salEndpoint = 'https://search.openfoodfacts.org/search';
  static const String _offLegacyEndpoint =
      'https://world.openfoodfacts.org/cgi/search.pl';
  static const String _spoonBase = 'https://api.spoonacular.com';
  static const String userAgent = 'GymFi - Android - Version 1.2';

  /// Spoonacular costs points, so identical complete searches reuse the
  /// previous answer for five minutes instead of spending the allowance again.
  static final Map<String, _CachedReport> _cache = <String, _CachedReport>{};

  static const List<String> _sourceOrder = <String>[
    'Open Food Facts',
    'USDA',
    'Spoonacular',
  ];

  /// A new or removed key must not keep serving an answer made with the old
  /// source list.
  static void clearCache() => _cache.clear();

  Future<List<FoodResult>> search(String query) async =>
      (await searchAll(query)).results;

  /// One cheap request with a candidate key. Returns null when the key works,
  /// or a short reason when it does not. Nothing is cached or saved here.
  Future<String?> testKey(String database, String key) async {
    final String clean = key.trim();
    if (clean.isEmpty) return 'Enter a key first.';
    final Uri uri = database == 'usda'
        ? Uri.https(
            'api.nal.usda.gov',
            '/fdc/v1/foods/search',
            <String, String>{
              'api_key': clean,
              'query': 'apple',
              'pageSize': '1',
            },
          )
        : Uri.https(
            'api.spoonacular.com',
            '/food/ingredients/search',
            <String, String>{'apiKey': clean, 'query': 'apple', 'number': '1'},
          );
    try {
      final http.Response response = await _client
          .get(uri, headers: const <String, String>{'User-Agent': userAgent})
          .timeout(_timeout);
      if (response.statusCode == 200) return null;
      if (response.statusCode == 401 || response.statusCode == 403) {
        return 'The key was rejected.';
      }
      if (response.statusCode == 429) return 'The daily limit is used up.';
      return 'The service returned ${response.statusCode}.';
    } catch (_) {
      return 'Could not connect. Check the network and try again.';
    }
  }

  /// Emits one report as each source answers.
  ///
  /// The old path used `Future.wait`, so the slowest database held every row
  /// back and the source order decided the list. This path starts all three at
  /// the same time, emits the first answer at once, and ranks the rows by how
  /// well they match the typed words.
  Stream<FoodSearchReport> searchStream(String query) async* {
    final String trimmed = query.trim();
    final String key = trimmed.toLowerCase();
    if (key.isEmpty) {
      yield const FoodSearchReport(
        results: <FoodResult>[],
        counts: <String, int>{},
        failed: <String>[],
      );
      return;
    }

    final _CachedReport? cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 5)) {
      yield cached.report;
      return;
    }

    final List<_TimedSource> answered = <_TimedSource>[];
    final List<String> pending = List<String>.of(_sourceOrder);
    final Map<String, int> timings = <String, int>{};

    // These futures start together. `Stream.fromFutures` yields each one as it
    // completes, so a fast source is visible while a slow one is still open.
    final List<Future<_TimedSource>> futures = <Future<_TimedSource>>[
      _timed(_searchOff(trimmed)),
      _timed(_searchUsda(trimmed)),
      _timed(_searchSpoonacular(trimmed)),
    ];

    await for (final _TimedSource timed in Stream<_TimedSource>.fromFutures(
      futures,
    )) {
      answered.add(timed);
      pending.remove(timed.source.label);
      timings[timed.source.label] = timed.milliseconds;
      yield _reportFrom(trimmed, answered, pending, timings);
    }

    final FoodSearchReport report = _reportFrom(
      trimmed,
      answered,
      const <String>[],
      timings,
    );
    if (report.results.isNotEmpty) {
      _cached(report, key);
      return;
    }

    final List<FoodResult> offline = searchOfflineFoods(trimmed);
    if (offline.isNotEmpty) {
      yield _cached(
        FoodSearchReport(
          results: rankResults(trimmed, offline),
          counts: <String, int>{...report.counts, 'Offline': offline.length},
          failed: report.failed,
          unconfigured: report.unconfigured,
          timings: report.timings,
        ),
        key,
      );
      return;
    }
    // Never cache a source failure. A retry after a transient 503 must make a
    // new request instead of returning the failure for five minutes.
    if (report.failed.isEmpty) _cached(report, key);
  }

  Future<FoodSearchReport> searchAll(String query) async {
    FoodSearchReport? last;
    await for (final FoodSearchReport report in searchStream(query)) {
      last = report;
    }
    return last ??
        const FoodSearchReport(
          results: <FoodResult>[],
          counts: <String, int>{},
          failed: <String>[],
        );
  }

  Future<_TimedSource> _timed(Future<_Source> future) async {
    final Stopwatch watch = Stopwatch()..start();
    final _Source source = await future;
    watch.stop();
    return _TimedSource(source, watch.elapsedMilliseconds);
  }

  FoodSearchReport _reportFrom(
    String query,
    List<_TimedSource> answered,
    List<String> pending,
    Map<String, int> timings,
  ) {
    final List<_Source> sources = answered
        .map((_TimedSource timed) => timed.source)
        .toList(growable: false);
    return FoodSearchReport(
      results: rankResults(
        query,
        sources.expand((_Source source) => source.items),
      ),
      counts: <String, int>{
        for (final _Source source in sources)
          if (source.items.isNotEmpty) source.label: source.items.length,
      },
      failed: <String>[
        for (final _Source source in sources)
          if (!source.ok) source.label,
      ],
      unconfigured: <String>[
        for (final _Source source in sources)
          if (!source.configured) source.label,
      ],
      pending: List<String>.unmodifiable(pending),
      timings: Map<String, int>.unmodifiable(timings),
    );
  }

  /// One mixed list: exact names, prefixes, token matches, then word distance.
  /// The source is a label on the row, never the sort key.
  static List<FoodResult> rankResults(
    String query,
    Iterable<FoodResult> items,
  ) {
    final Set<String> seen = <String>{};
    final List<_ScoredFood> scored = <_ScoredFood>[];
    for (final FoodResult item in items) {
      final String key = _dedupeKey(item);
      if (key.isEmpty || !seen.add(key)) continue;
      scored.add(_ScoredFood(item, relevanceScore(query, item.name)));
    }
    scored.sort((_ScoredFood a, _ScoredFood b) {
      final int byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final int byLength = a.item.name.length.compareTo(b.item.name.length);
      if (byLength != 0) return byLength;
      return a.item.name.compareTo(b.item.name);
    });
    return scored
        .map((_ScoredFood entry) => entry.item)
        .toList(growable: false);
  }

  static double relevanceScore(String query, String name) {
    final String q = _normalise(query);
    final String n = _normalise(name);
    if (q.isEmpty || n.isEmpty) return 0;
    if (n == q) return 1000;
    if (n.startsWith('$q ')) return 900;
    if (n.startsWith(q)) return 850;
    final List<String> words = n.split(' ');
    if (words.contains(q)) return 800;
    final List<String> queryWords = q.split(' ');
    if (queryWords.length > 1 && queryWords.every(words.contains)) {
      return 750;
    }
    int prefixMatches = 0;
    for (final String word in queryWords) {
      if (words.any((String candidate) => candidate.startsWith(word))) {
        prefixMatches++;
      }
    }
    if (prefixMatches > 0) {
      return 600 + 50 * prefixMatches / queryWords.length;
    }
    int distance = _levenshtein(q, n);
    for (final String word in words) {
      final int candidate = _levenshtein(q, word);
      if (candidate < distance) distance = candidate;
    }
    if (distance <= 1) return 500;
    if (distance <= 2) return 400;
    if (distance <= 4) return 300 - 25.0 * (distance - 2);
    return 0;
  }

  static String _normalise(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final String left = a.length > 64 ? a.substring(0, 64) : a;
    final String right = b.length > 64 ? b.substring(0, 64) : b;
    List<int> previous = List<int>.generate(right.length + 1, (int i) => i);
    for (int i = 0; i < left.length; i++) {
      final List<int> current = <int>[i + 1];
      for (int j = 0; j < right.length; j++) {
        final int cost = left.codeUnitAt(i) == right.codeUnitAt(j) ? 0 : 1;
        final int insert = current[j] + 1;
        final int delete = previous[j + 1] + 1;
        final int replace = previous[j] + cost;
        current.add(
          insert < delete
              ? (insert < replace ? insert : replace)
              : (delete < replace ? delete : replace),
        );
      }
      previous = current;
    }
    return previous.last;
  }

  /// Do not cache a partial answer: a failed source, or one that has no key
  /// yet, should be retried next time.
  FoodSearchReport _cached(FoodSearchReport report, String key) {
    if (report.isComplete &&
        report.failed.isEmpty &&
        report.unconfigured.isEmpty) {
      _cache[key] = _CachedReport(report, DateTime.now());
      if (_cache.length > 24) _cache.remove(_cache.keys.first);
    }
    return report;
  }

  static String _dedupeKey(FoodResult item) {
    // Names alone merge two brands; the energy value keeps them apart.
    final String name = item.name.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    return '$name|${item.caloriesPer100g.round()}';
  }

  Future<_Source> _searchUsda(String query) async {
    if (!AppKeys.hasUsda) {
      return const _Source('USDA', <FoodResult>[], configured: false);
    }
    try {
      final Uri uri = Uri.parse(_usdaEndpoint).replace(
        queryParameters: <String, String>{
          'api_key': AppKeys.usda,
          'query': query,
          'pageSize': '25',
          'dataType': 'Foundation,Branded,SR Legacy',
        },
      );
      final http.Response response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        return const _Source('USDA', <FoodResult>[], ok: false);
      }
      return _Source('USDA', mapUsda(jsonDecode(response.body)));
    } catch (_) {
      return const _Source('USDA', <FoodResult>[], ok: false);
    }
  }

  /// Open Food Facts removed full-text search from the v2/v3 product API.
  /// Search-a-licious is the official replacement, but it is often slow and
  /// the legacy `/cgi/search.pl` route is rate-limited. They have different
  /// failures, so both start together and the first useful answer wins
  /// instead of waiting for one to time out before trying the other.
  Future<_Source> _searchOff(String query) {
    final Completer<_Source> done = Completer<_Source>();
    final List<_Source> answers = <_Source>[];
    void finish(_Source source) {
      answers.add(source);
      if (done.isCompleted) return;
      if (source.ok && source.items.isNotEmpty) {
        done.complete(source);
        return;
      }
      if (answers.length == 2) done.complete(_bestOff(answers));
    }

    _searchSal(query).then(finish);
    _searchOffLegacy(query).then(finish);
    return done.future;
  }

  static _Source _bestOff(List<_Source> answers) {
    for (final _Source source in answers) {
      if (source.ok && source.items.isNotEmpty) return source;
    }
    for (final _Source source in answers) {
      if (source.ok) return source;
    }
    return answers.last;
  }

  Future<_Source> _searchSal(String query) async {
    try {
      final Uri uri = Uri.parse(_salEndpoint).replace(
        queryParameters: <String, String>{
          'q': query,
          'page_size': '20',
          'fields': 'code,product_name,brands,nutriments,serving_size,serving_quantity',
        },
      );
      final http.Response response = await _client
          .get(uri, headers: <String, String>{'User-Agent': userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return const _Source('Open Food Facts', <FoodResult>[], ok: false);
      }
      return _Source('Open Food Facts', mapOffHits(jsonDecode(response.body)));
    } catch (_) {
      return const _Source('Open Food Facts', <FoodResult>[], ok: false);
    }
  }

  Future<_Source> _searchOffLegacy(String query) async {
    try {
      final Uri uri = Uri.parse(_offLegacyEndpoint).replace(
        queryParameters: <String, String>{
          'search_terms': query,
          'json': '1',
          'page_size': '20',
        },
      );
      final http.Response response = await _client
          .get(uri, headers: <String, String>{'User-Agent': userAgent})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return const _Source('Open Food Facts', <FoodResult>[], ok: false);
      }
      return _Source(
        'Open Food Facts',
        mapOffSearch(jsonDecode(response.body)),
      );
    } catch (_) {
      return const _Source('Open Food Facts', <FoodResult>[], ok: false);
    }
  }

  Future<_Source> _searchSpoonacular(String query) async {
    if (!AppKeys.hasSpoonacular) {
      return const _Source('Spoonacular', <FoodResult>[], configured: false);
    }
    if (query.length < 3) {
      return const _Source('Spoonacular', <FoodResult>[]);
    }
    try {
      final Uri uri = Uri.parse('$_spoonBase/food/products/search').replace(
        queryParameters: <String, String>{
          'query': query,
          'number': '3',
          'addProductInformation': 'true',
          'apiKey': AppKeys.spoonacular,
        },
      );
      final http.Response response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        return const _Source('Spoonacular', <FoodResult>[], ok: false);
      }
      return _Source(
        'Spoonacular',
        mapSpoonacularSearch(jsonDecode(response.body)),
      );
    } catch (_) {
      return const _Source('Spoonacular', <FoodResult>[], ok: false);
    }
  }

  // ---------------------------------------------------------------------------
  // Pure mappers (unit-tested against fixtures)
  // ---------------------------------------------------------------------------

  static List<FoodResult> mapUsda(Object? payload) {
    final Map<String, dynamic> data = jMap(payload);
    return <FoodResult>[
      for (final Map<String, dynamic> food in jMapList(data['foods']))
        mapUsdaFood(food),
    ];
  }

  static FoodResult mapUsdaFood(Map<String, dynamic> food) {
    final List<Map<String, dynamic>> nutrients = jMapList(
      food['foodNutrients'],
    );

    double nutrient(String name) {
      final String needle = name.toLowerCase();
      for (final Map<String, dynamic> entry in nutrients) {
        final String label = jStr(entry['nutrientName']).toLowerCase();
        if (label.contains(needle) || label == needle) {
          return jNum(entry['value']);
        }
      }
      return 0;
    }

    /// SR Legacy reports both `Energy … kJ` and `Energy … KCAL`, often with
    /// the kilojoule row first. Taking the first match labelled a 271 kcal
    /// food as 1,140 kcal. Prefer an explicit KCAL row, otherwise convert kJ.
    double energy() {
      double? kilojoules;
      double? firstValue;
      for (final Map<String, dynamic> entry in nutrients) {
        final String label = jStr(entry['nutrientName']).toLowerCase();
        if (!label.contains('energy')) continue;
        final double value = jNum(entry['value']);
        firstValue ??= value;
        final String unit = jStr(entry['unitName']).toUpperCase();
        if (unit == 'KCAL' || unit == 'CAL') return value;
        if (unit == 'KJ') kilojoules ??= value;
      }
      if (kilojoules != null) return kilojoules / 4.184;
      return firstValue ?? 0;
    }

    String displayName = jStr(food['description']);
    final String brandName = jStr(food['brandName']);
    final String brandOwner = jStr(food['brandOwner']);
    if (brandName.isNotEmpty) {
      displayName = '$brandName - $displayName';
    } else if (brandOwner.isNotEmpty) {
      displayName = '$brandOwner - $displayName';
    }

    final List<FoodMeasure> measures = <FoodMeasure>[
      const FoodMeasure(label: '100g', gramWeight: 100),
    ];

    for (final Map<String, dynamic> measure in jMapList(food['foodMeasures'])) {
      final String dissemination = jStr(measure['disseminationText']);
      final String rawLabel = dissemination.isNotEmpty
          ? dissemination
          : jStr(measure['modifier']);
      if (rawLabel.isEmpty) continue;
      final double grams = jNum(measure['gramWeight'], 100);
      final String label = rawLabel[0].toUpperCase() + rawLabel.substring(1);
      if (!measures.any(
        (FoodMeasure m) => m.label.toLowerCase() == label.toLowerCase(),
      )) {
        measures.add(FoodMeasure(label: label, gramWeight: grams));
      }
    }

    applyUsdaFallbacks(displayName.toLowerCase(), measures);

    return FoodResult(
      name: displayName,
      caloriesPer100g: energy(),
      proteinPer100g: nutrient('Protein'),
      carbsPer100g: nutrient('Carbohydrate'),
      fatsPer100g: nutrient('Total lipid'),
      sodiumPer100g: nutrient('Sodium'),
      measures: measures,
      source: 'USDA',
    );
  }

  /// Finds the food whose `gtinUpc` matches the scanned barcode (USDA search
  /// matches UPCs in `query`, but it can also return partial matches).
  static FoodResult? mapUsdaBarcode(Object? payload, String barcode) {
    for (final Map<String, dynamic> food in jMapList(jMap(payload)['foods'])) {
      if (_barcodesMatch(jStr(food['gtinUpc']), barcode)) {
        return mapUsdaFood(food);
      }
    }
    return null;
  }

  static bool _barcodesMatch(String a, String b) {
    String normalise(String value) {
      final String digits = value.replaceAll(RegExp(r'[^0-9]'), '');
      return digits.replaceFirst(RegExp(r'^0+'), '');
    }

    final String left = normalise(a);
    final String right = normalise(b);
    return left.isNotEmpty && left == right;
  }

  static List<FoodResult> mapOffSearch(Object? payload) {
    final Map<String, dynamic> data = jMap(payload);
    return <FoodResult>[
      for (final Map<String, dynamic> product in jMapList(data['products']))
        _mapOffProduct(product),
    ];
  }

  /// Search-a-licious wraps products in `hits` instead of `products`.
  static List<FoodResult> mapOffHits(Object? payload) {
    final Map<String, dynamic> data = jMap(payload);
    return <FoodResult>[
      for (final Map<String, dynamic> product in jMapList(data['hits']))
        _mapOffProduct(product),
    ];
  }

  /// Product endpoint payload (`{status, product}` for v0, `{product}` for v2).
  static FoodResult? mapOffProductPayload(Object? payload) {
    final Map<String, dynamic> product = jMap(jMap(payload)['product']);
    if (product.isEmpty) return null;
    return _mapOffProduct(product);
  }

  static FoodResult _mapOffProduct(Map<String, dynamic> product) {
    String displayName = jStr(product['product_name']);
    if (displayName.isEmpty) displayName = jStr(product['product_name_en']);
    if (displayName.isEmpty) displayName = 'Unknown Product';

    final String brands = _brandLabel(product['brands']);
    if (brands.isNotEmpty) {
      displayName = '$brands - $displayName';
    }

    final Map<String, dynamic> nutriments = jMap(product['nutriments']);
    final double? energyKcal = _nullableNum(
      nutriments['energy-kcal_100g'] ?? nutriments['energy-kcal'],
    );
    final double? energyKj = _nullableNum(
      nutriments['energy-kj_100g'] ?? nutriments['energy-kj'],
    );
    final double calories =
        energyKcal ?? (energyKj != null ? energyKj / 4.184 : 0);

    final List<FoodMeasure> measures = <FoodMeasure>[
      const FoodMeasure(label: '100g', gramWeight: 100),
      ..._servingMeasures(product),
    ];

    applyUsdaFallbacks(displayName.toLowerCase(), measures);

    return FoodResult(
      name: displayName,
      caloriesPer100g: calories,
      proteinPer100g: _double(
        nutriments['proteins_100g'] ?? nutriments['proteins'],
      ),
      carbsPer100g: _double(
        nutriments['carbohydrates_100g'] ?? nutriments['carbohydrates'],
      ),
      fatsPer100g: _double(nutriments['fat_100g'] ?? nutriments['fat']),
      sodiumPer100g:
          _double(nutriments['sodium_100g'] ?? nutriments['sodium']) * 1000,
      measures: measures,
      source: 'Open Food Facts',
    );
  }

  /// Search-a-licious returns brands as tags (`["xx:kirkland"]`), legacy as a
  /// comma string (`"Barebells"`).
  static String _brandLabel(Object? brands) {
    if (brands is List) {
      final List<String> cleaned = <String>[];
      for (final Object? brand in brands) {
        String value = brand.toString();
        value = value.replaceFirst(RegExp(r'^[a-z]{2}:'), '');
        value = value.replaceAll('-', ' ').trim();
        if (value.isNotEmpty) cleaned.add(_titleCase(value));
      }
      return cleaned.join(', ');
    }
    return _titleCase(jStr(brands));
  }

  static String _titleCase(String value) => value
      .split(RegExp(r'\s+'))
      .where((String word) => word.isNotEmpty)
      .map((String word) => word[0].toUpperCase() + word.substring(1))
      .join(' ');

  static List<FoodResult> mapSpoonacularSearch(Object? payload) {
    final Map<String, dynamic> data = jMap(payload);
    final List<FoodResult> results = <FoodResult>[];
    for (final Map<String, dynamic> product in jMapList(data['products'])) {
      final FoodResult? mapped = _mapSpoonProduct(product);
      if (mapped != null) results.add(mapped);
    }
    return results;
  }

  static FoodResult? mapSpoonProduct(Object? payload) =>
      _mapSpoonProduct(jMap(payload));

  /// Spoonacular nutrition is per serving; convert to the app's per-100 g
  /// basis using the serving weight when the API exposes it.
  static FoodResult? _mapSpoonProduct(Map<String, dynamic> product) {
    final String name = jStr(product['title']).trim();
    if (name.isEmpty) return null;

    final List<Map<String, dynamic>> nutrients = jMapList(
      jMap(product['nutrition'])['nutrients'],
    );
    double amount(String nutrient) {
      for (final Map<String, dynamic> entry in nutrients) {
        if (jStr(entry['name']).toLowerCase() == nutrient.toLowerCase()) {
          return jNum(entry['amount']);
        }
      }
      return 0;
    }

    String unit(String nutrient) {
      for (final Map<String, dynamic> entry in nutrients) {
        if (jStr(entry['name']).toLowerCase() == nutrient.toLowerCase()) {
          return jStr(entry['unit']).toLowerCase();
        }
      }
      return '';
    }

    final double? servingGrams = _spoonServingGrams(product);
    final double basis = servingGrams ?? 100;
    final double factor = basis <= 0 ? 1 : 100 / basis;

    double sodium = amount('Sodium');
    if (unit('Sodium') == 'g') sodium *= 1000;

    final List<FoodMeasure> measures = <FoodMeasure>[
      const FoodMeasure(label: '100g', gramWeight: 100),
      if (servingGrams != null && servingGrams > 0)
        FoodMeasure(
          label: 'Serving (${_trim(servingGrams)}g)',
          gramWeight: servingGrams,
        ),
    ];

    return FoodResult(
      name: name,
      caloriesPer100g: amount('Calories') * factor,
      proteinPer100g: amount('Protein') * factor,
      carbsPer100g: amount('Carbohydrates') * factor,
      fatsPer100g: amount('Fat') * factor,
      sodiumPer100g: sodium * factor,
      measures: measures,
      source: 'Spoonacular',
    );
  }

  /// Spoonacular exposes `{number, size, unit, raw}`. `size` is the serving
  /// weight when the unit is grams; otherwise the parenthesised gram weight in
  /// `raw` ("1 container (150 g)") is the only reliable number.
  static double? _spoonServingGrams(Map<String, dynamic> product) {
    final Map<String, dynamic> servings = jMap(product['servings']);
    final double size = jNum(servings['size']);
    final String unit = jStr(servings['unit']).toLowerCase();
    if (size > 0 && (unit == 'g' || unit == 'gram' || unit == 'grams')) {
      return size;
    }
    final String raw = jStr(servings['raw']);
    if (raw.isEmpty) return null;
    double? grams;
    for (final RegExpMatch match in RegExp(
      r'(\d+(?:\.\d+)?)\s*g\b',
      caseSensitive: false,
    ).allMatches(raw)) {
      grams = double.tryParse(match.group(1) ?? '');
    }
    return grams;
  }

  /// Fallbacks shared by USDA and Open Food Facts. Eggs get sizes, honey and
  /// syrup get spoons, and rice gets a cup so the unit picker is not limited to
  /// grams and a database serving.
  static void applyUsdaFallbacks(String lowerName, List<FoodMeasure> measures) {
    final bool hasEggSize = measures.any(
      (FoodMeasure m) =>
          RegExp('large|medium|small', caseSensitive: false).hasMatch(m.label),
    );
    if (lowerName.contains('egg') && !hasEggSize) {
      measures.add(const FoodMeasure(label: 'Large Piece', gramWeight: 50));
      measures.add(const FoodMeasure(label: 'Medium Piece', gramWeight: 44));
      measures.add(const FoodMeasure(label: 'Small Piece', gramWeight: 38));
    }
    final bool hasSpoon = measures.any(
      (FoodMeasure m) =>
          RegExp('spoon', caseSensitive: false).hasMatch(m.label),
    );
    if ((lowerName.contains('honey') || lowerName.contains('syrup')) &&
        !hasSpoon) {
      measures.add(const FoodMeasure(label: 'Tablespoon', gramWeight: 21));
      measures.add(const FoodMeasure(label: 'Teaspoon', gramWeight: 7));
      measures.add(const FoodMeasure(label: 'Coffee Spoon', gramWeight: 5));
    }
    final bool hasCup = measures.any(
      (FoodMeasure m) => m.label.toLowerCase().contains('cup'),
    );
    if ((lowerName.contains('honey') || lowerName.contains('syrup')) &&
        !hasCup) {
      measures.add(const FoodMeasure(label: 'Cup', gramWeight: 340));
    }
    if (RegExp(r'\brice\b').hasMatch(lowerName) && !hasCup) {
      final bool dry =
          lowerName.contains('raw') ||
          lowerName.contains('dry') ||
          lowerName.contains('uncooked');
      measures.add(FoodMeasure(label: 'Cup', gramWeight: dry ? 185 : 158));
    }
  }

  /// Shared Open Food Facts serving-size parsing (`serving_quantity` first,
  /// then a `serving_size` string such as "30 g" or "1 oz").
  static List<FoodMeasure> servingMeasures(Map<String, dynamic> product) =>
      _servingMeasures(product);

  static List<FoodMeasure> _servingMeasures(Map<String, dynamic> product) {
    final String servingSize = jStr(product['serving_size']);

    // "0.333 package (52 g)" must become 52 g, not 0.333 g. Open Food Facts
    // often stores a package fraction in `serving_quantity`; the parenthesised
    // gram weight is the reliable number.
    final double? parenthesised = _gramsInParentheses(servingSize);
    if (parenthesised != null && parenthesised > 0) {
      return <FoodMeasure>[
        FoodMeasure(
          label: 'Serving (${_trim(parenthesised)}g)',
          gramWeight: parenthesised,
        ),
      ];
    }

    final double? quantity = _leadingNumber(jStr(product['serving_quantity']));
    if (quantity != null && quantity > 0) {
      return <FoodMeasure>[
        FoodMeasure(
          label: 'Serving (${_trim(quantity)}g)',
          gramWeight: quantity,
        ),
      ];
    }

    if (servingSize.isEmpty) return const <FoodMeasure>[];
    final RegExpMatch? match = RegExp(
      r'(\d+(?:\.\d+)?)\s*(g|ml|piece|each|oz)',
      caseSensitive: false,
    ).firstMatch(servingSize);
    if (match == null) return const <FoodMeasure>[];
    double grams = double.tryParse(match.group(1) ?? '') ?? 0;
    if ((match.group(2) ?? '').toLowerCase() == 'oz') {
      grams *= 28.35;
    }
    if (grams <= 0) return const <FoodMeasure>[];
    return <FoodMeasure>[
      FoodMeasure(label: 'Serving (${_trim(grams)}g)', gramWeight: grams),
    ];
  }

  static double? _gramsInParentheses(String value) {
    final RegExpMatch? match = RegExp(
      r'\(\s*(\d+(?:\.\d+)?)\s*g(?:rams)?\s*\)',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  /// Mimics JavaScript's `parseFloat`: parses a leading number and ignores a
  /// trailing unit ("30 g" -> 30).
  static double? _leadingNumber(String value) {
    final RegExpMatch? match = RegExp(r'^\s*(-?\d+(?:\.\d+)?)')
        .firstMatch(value);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  static double? _nullableNum(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static double _double(Object? value) => _nullableNum(value) ?? 0;

  static String _trim(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
