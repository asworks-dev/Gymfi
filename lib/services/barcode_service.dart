// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/keys.dart';
import '../models/food_result.dart';
import 'food_service.dart';

class BarcodeLookup {
  const BarcodeLookup({required this.food, required this.source});

  final FoodResult food;
  final String source;
}

/// Resolves a scanned barcode against every food database the app has:
///
/// 1. Open Food Facts product endpoint (largest packaged-food coverage);
/// 2. USDA FoodData Central, matching the exact `gtinUpc`;
/// 3. Spoonacular grocery products by UPC.
///
/// The original web app only used Open Food Facts, so a missing product looked
/// like "unknown barcode" even when another database had it.
class BarcodeService {
  BarcodeService({http.Client? client, this.timeout = defaultTimeout})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  // Three sources in sequence; keep the worst case under half a minute.
  static const Duration defaultTimeout = Duration(seconds: 8);
  static const String _offProductEndpoint = 'https://world.openfoodfacts.org/api/v2/product';
  static const String _usdaEndpoint = 'https://api.nal.usda.gov/fdc/v1/foods/search';
  static const String _spoonBase = 'https://api.spoonacular.com';

  /// The whole lookup has one budget, not one budget per source. Three slow
  /// databases must not hold the scanner for 24 seconds.
  Future<BarcodeLookup?> lookup(
    String barcode, {
    void Function(String)? onProgress,
  }) async {
    final String code = barcode.trim();
    if (code.isEmpty) return null;
    try {
      return await _lookupAll(code, onProgress).timeout(timeout);
    } on TimeoutException {
      return null;
    }
  }

  Future<BarcodeLookup?> _lookupAll(
    String code,
    void Function(String)? onProgress,
  ) async {
    onProgress?.call('Checking Open Food Facts…');
    final FoodResult? off = await _off(code);
    if (off != null) return BarcodeLookup(food: off, source: 'Open Food Facts');

    onProgress?.call('Checking USDA…');
    final FoodResult? usda = await _usda(code);
    if (usda != null) return BarcodeLookup(food: usda, source: 'USDA');

    onProgress?.call('Checking Spoonacular…');
    final FoodResult? spoon = await _spoonacular(code);
    if (spoon != null) return BarcodeLookup(food: spoon, source: 'Spoonacular');

    return null;
  }

  Future<FoodResult?> _off(String code) async {
    try {
      final http.Response response = await _client.get(
        Uri.parse('$_offProductEndpoint/$code.json'),
        headers: <String, String>{'User-Agent': FoodService.userAgent},
      ).timeout(timeout);
      if (response.statusCode != 200) return null;
      return FoodService.mapOffProductPayload(jsonDecode(response.body));
    } catch (_) {
      return null;
    }
  }

  Future<FoodResult?> _usda(String code) async {
    if (!AppKeys.hasUsda) return null;
    try {
      final Uri uri = Uri.parse(_usdaEndpoint).replace(
        queryParameters: <String, String>{
          'api_key': AppKeys.usda,
          'query': code,
          'pageSize': '5',
        },
      );
      final http.Response response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      return FoodService.mapUsdaBarcode(jsonDecode(response.body), code);
    } catch (_) {
      return null;
    }
  }

  Future<FoodResult?> _spoonacular(String code) async {
    if (!AppKeys.hasSpoonacular) return null;
    try {
      final Uri uri = Uri.parse('$_spoonBase/food/products/upc/$code').replace(
        queryParameters: <String, String>{'apiKey': AppKeys.spoonacular},
      );
      final http.Response response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      return FoodService.mapSpoonProduct(jsonDecode(response.body));
    } catch (_) {
      return null;
    }
  }

  /// Backwards-compatible Open Food Facts mapper (used by older tests).
  static FoodResult? mapProduct(Object? payload) =>
      FoodService.mapOffProductPayload(payload);
}
