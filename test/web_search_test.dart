// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/services/web_search_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _body(List<Map<String, dynamic>> rows) =>
    jsonEncode(<String, dynamic>{'ok': true, 'results': rows});

void main() {
  setUp(WebSearchService.clearCache);

  test('parses five public results and asks for the web index', () async {
    Uri? called;
    final MockClient client = MockClient((http.Request request) async {
      called = request.url;
      return http.Response(
        _body(<Map<String, dynamic>>[
          for (int i = 1; i <= 6; i++)
            <String, dynamic>{
              'title': 'Result $i',
              'url': 'https://example.com/$i',
              'snippet': '<b>Rice</b> &amp; beans $i',
              'published_at': '2026-12-0$i',
            },
        ]),
        200,
      );
    });
    final WebSearchService service = WebSearchService(client: client);

    final WebSearchResponse result = await service.search(' rice beans ');

    expect(result.ok, isTrue);
    expect(result.query, 'rice beans');
    expect(result.hits, hasLength(5));
    expect(result.hits.first.title, 'Result 1');
    expect(result.hits.first.url, 'https://example.com/1');
    expect(result.hits.first.snippet, 'Rice & beans 1');
    expect(result.hits.first.publishedAt, '2026-12-01');
    expect(called!.queryParameters['index'], 'web');
    expect(called!.queryParameters['q'], 'rice beans');
    expect(called!.queryParameters['size'], '5');
  });

  test('caches a successful query for ten minutes', () async {
    int calls = 0;
    final MockClient client = MockClient((http.Request request) async {
      calls++;
      return http.Response(
        _body(<Map<String, dynamic>>[
          <String, dynamic>{
            'title': 'One',
            'url': 'https://example.com',
            'snippet': 'A snippet',
          },
        ]),
        200,
      );
    });
    final WebSearchService service = WebSearchService(client: client);

    await service.search('gymfi');
    final WebSearchResponse second = await service.search('gymfi');

    expect(calls, 1);
    expect(second.hits.single.title, 'One');
  });

  test('a failed request returns a short reason, not an exception', () async {
    final WebSearchService service = WebSearchService(
      client: MockClient((http.Request request) async {
        return http.Response('busy', 503);
      }),
    );

    final WebSearchResponse result = await service.search('gymfi');

    expect(result.ok, isFalse);
    expect(result.hits, isEmpty);
    expect(result.error, contains('503'));
  });

  test('a timeout returns a short reason', () async {
    final WebSearchService service = WebSearchService(
      timeout: const Duration(milliseconds: 5),
      client: MockClient((http.Request request) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response(_body(const <Map<String, dynamic>>[]), 200);
      }),
    );

    final WebSearchResponse result = await service.search('gymfi');

    expect(result.ok, isFalse);
    expect(result.error, contains('too long'));
  });

  test('a short query never touches the network', () async {
    int calls = 0;
    final WebSearchService service = WebSearchService(
      client: MockClient((http.Request request) async {
        calls++;
        return http.Response(_body(const <Map<String, dynamic>>[]), 200);
      }),
    );

    final WebSearchResponse result = await service.search('a');

    expect(result.ok, isFalse);
    expect(calls, 0);
  });

  test('malformed JSON returns a reason', () async {
    final WebSearchService service = WebSearchService(
      client: MockClient((http.Request request) async {
        return http.Response('not json', 200);
      }),
    );

    final WebSearchResponse result = await service.search('gymfi');

    expect(result.ok, isFalse);
    expect(result.error, contains('Could not reach'));
  });
}
