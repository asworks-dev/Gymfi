// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/json_helpers.dart';

/// One public web result. The app only needs a title, link and short snippet
/// for the model to read and cite.
class WebSearchHit {
  const WebSearchHit({
    required this.title,
    required this.url,
    required this.snippet,
    this.publishedAt = '',
  });

  final String title;
  final String url;
  final String snippet;
  final String publishedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'url': url,
    'snippet': snippet,
    if (publishedAt.isNotEmpty) 'published': publishedAt,
  };
}

class WebSearchResponse {
  const WebSearchResponse({
    required this.query,
    this.hits = const <WebSearchHit>[],
    this.error = '',
  });

  final String query;
  final List<WebSearchHit> hits;
  final String error;

  bool get ok => error.isEmpty;
}

/// Keyless public web search through FreeSerp's own index.
///
/// No account, key or setup is needed. The free service can rate-limit or be
/// unavailable, so every failure is returned as a short reason and the chat
/// can continue. A successful answer is cached for ten minutes.
class WebSearchService {
  WebSearchService({
    http.Client? client,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _endpoint = endpoint ?? Uri.parse('https://freeserp.ai/api.php');

  final http.Client _client;
  final Uri _endpoint;
  final Duration timeout;

  static const Duration _cacheLife = Duration(minutes: 10);
  static final Map<String, _CachedSearch> _cache = <String, _CachedSearch>{};

  static void clearCache() => _cache.clear();

  Future<WebSearchResponse> search(String query) async {
    final String clean = query.trim();
    if (clean.length < 2) {
      return WebSearchResponse(
        query: clean,
        error: 'Enter at least two characters to search the web.',
      );
    }
    final String key = clean.toLowerCase();
    final _CachedSearch? cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheLife) {
      return cached.response;
    }

    try {
      final Uri uri = _endpoint.replace(
        queryParameters: <String, String>{
          'index': 'web',
          'q': clean,
          'size': '5',
        },
      );
      final http.Response response = await _client
          .get(
            uri,
            headers: const <String, String>{
              'Accept': 'application/json',
              'User-Agent': 'GymFi/1.2 (keyless web search)',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        return WebSearchResponse(
          query: clean,
          error: 'Web search returned ${response.statusCode}. Try again.',
        );
      }
      final Map<String, dynamic> data = jMap(jsonDecode(response.body));
      if (data['ok'] == false) {
        final String message = jStr(data['error']);
        return WebSearchResponse(
          query: clean,
          error: message.isEmpty ? 'Web search found no answer.' : message,
        );
      }
      final List<WebSearchHit> hits = <WebSearchHit>[];
      for (final Map<String, dynamic> row in jMapList(data['results'])) {
        final String title = _clean(jStr(row['title']));
        final String url = jStr(row['url']);
        final String snippet = _clean(jStr(row['snippet']));
        if (title.isEmpty || url.isEmpty) continue;
        hits.add(
          WebSearchHit(
            title: title,
            url: url,
            snippet: snippet.length > 320
                ? '${snippet.substring(0, 317)}…'
                : snippet,
            publishedAt: jStr(row['published_at']),
          ),
        );
        if (hits.length == 5) break;
      }
      final WebSearchResponse result = WebSearchResponse(
        query: clean,
        hits: hits,
      );
      _cache[key] = _CachedSearch(result, DateTime.now());
      return result;
    } on TimeoutException {
      return WebSearchResponse(
        query: clean,
        error: 'Web search took too long. Try a shorter question.',
      );
    } catch (_) {
      return WebSearchResponse(
        query: clean,
        error: 'Could not reach web search. Check the connection.',
      );
    }
  }

  static String _clean(String value) =>
      _decodeEntities(value.replaceAll(RegExp(r'<[^>]+>'), ' '))
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  static String _decodeEntities(String value) {
    const Map<String, String> named = <String, String>{
      'amp': '&',
      'lt': '<',
      'gt': '>',
      'quot': '"',
      'apos': "'",
      'nbsp': ' ',
      'hellip': '…',
      'mdash': '—',
      'ndash': '–',
      'rsquo': '’',
      'lsquo': '‘',
      'ldquo': '“',
      'rdquo': '”',
    };
    String decoded = value.replaceAllMapped(
      RegExp(r'&([a-zA-Z]+);'),
      (Match match) => named[match.group(1)!] ?? match.group(0)!,
    );
    decoded = decoded.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (Match match) => String.fromCharCode(int.tryParse(match.group(1)!) ?? 63),
    );
    return decoded;
  }
}

class _CachedSearch {
  const _CachedSearch(this.response, this.at);

  final WebSearchResponse response;
  final DateTime at;
}
