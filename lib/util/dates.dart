// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:intl/intl.dart';

/// `yyyy-MM-dd`, the storage key used for workout logs, weights and photos.
String dateKeyOf(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// `MMM dd` – chart axis / dashboard header.
String shortDate(DateTime date) => DateFormat('MMM dd').format(date);

/// `MMMM dd, yyyy` – day detail sheets.
String longDate(DateTime date) => DateFormat('MMMM dd, yyyy').format(date);

/// `Dec 11, 2026` – progress photo captions and the gallery grid.
String photoDateLabel(DateTime date) => DateFormat('MMM d, yyyy').format(date);

/// `Fri, Dec 11, 2026` – the photo album header.
String photoDayLabel(DateTime date) => DateFormat('EEE, MMM d, yyyy').format(date);

/// `2026-12` – the key that groups photos into months.
String monthKeyOf(String dateKey) =>
    dateKey.length >= 7 ? dateKey.substring(0, 7) : dateKey;

/// True when a stored `yyyy-MM-dd` key matches what the user typed in a date
/// search. A full date, `dec 11`, `11 dec`, `11/12`, `2026-12` and a plain
/// month name all work; extra words narrow the result, they do not widen it.
bool dateMatchesQuery(String dateKey, String query) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final DateTime date = parseDateKey(dateKey);
  final String written = <String>[
    DateFormat('MMMM d, yyyy').format(date),
    DateFormat('MMM d, yyyy').format(date),
    DateFormat('EEEE, MMM d').format(date),
    DateFormat('d MMMM').format(date),
  ].join(' ').toLowerCase();
  final String haystack = <String>[
    written,
    dateKey,
    DateFormat('d/M/yyyy').format(date),
    DateFormat('M/d/yyyy').format(date),
    '${date.day}',
    '${date.month}',
    '${date.year}',
  ].join(' ').toLowerCase();
  if (haystack.contains(q)) return true;
  // "11/12" and "2026-12" should match across the separators.
  final String compactQuery = q.replaceAll(RegExp(r'[\s,./-]+'), '');
  final String compactHaystack = haystack.replaceAll(RegExp(r'[\s,./-]+'), '');
  if (compactQuery.isNotEmpty && compactHaystack.contains(compactQuery)) {
    return true;
  }
  // Words are matched against the written date only, so "dec 12" is not
  // satisfied by the 12 in the month number or the year.
  final List<String> words = q
      .split(RegExp(r'[\s,]+'))
      .where((String word) => word.isNotEmpty)
      .toList(growable: false);
  return words.isNotEmpty && words.every(written.contains);
}

/// `EEEE` – weekday name.
String weekdayName(DateTime date) => DateFormat('EEEE').format(date);

/// `EEE` – chart axis labels.
String weekdayShort(DateTime date) => DateFormat('EEE').format(date);

/// `EEEE, MMM dd` – session detail subtitle.
String weekdayDayMonth(DateTime date) => DateFormat('EEEE, MMM dd').format(date);

/// `EEEE, MMMM d` – the Today page header ("Tuesday, December 8").
String weekdayFullDate(DateTime date) => DateFormat('EEEE, MMMM d').format(date);

/// `EEEE, MMM d` – session rows in history and reports.
String weekdayMonthDay(DateTime date) => DateFormat('EEEE, MMM d').format(date);

/// `December 2026` – the history month switcher.
String monthTitle(DateTime date) => DateFormat('MMMM yyyy').format(date);

/// `Dec 1 – Dec 8, 2026` – report periods.
String dateRangeLabel(DateTime from, DateTime to) {
  final DateFormat day = DateFormat('MMM d');
  if (from.year == to.year) {
    final String end = DateFormat('MMM d, yyyy').format(to);
    return '${day.format(from)} – $end';
  }
  return '${DateFormat('MMM d, yyyy').format(from)} – '
      '${DateFormat('MMM d, yyyy').format(to)}';
}

/// `HH:mm` – meal timestamps.
String clockTime(DateTime date) => DateFormat('HH:mm').format(date);

/// Inverse of [dateKeyOf].
DateTime parseDateKey(String key) {
  final DateTime? parsed = DateTime.tryParse(key);
  return parsed ?? DateTime.now();
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
