// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:typed_data';

/// A dependency-free text PDF writer.
///
/// The reports only need headings, wrapped paragraphs and page breaks, so this
/// emits a valid PDF 1.4 document with the two base-14 Helvetica faces instead
/// of pulling a PDF engine into the app. Text outside Latin-1 is transliterated
/// rather than dropped.
class PdfLine {
  const PdfLine(
    this.text, {
    this.bold = false,
    this.size = 10.5,
    this.spaceBefore = 0,
  });

  final String text;
  final bool bold;
  final double size;
  final double spaceBefore;
}

const double _kPageWidth = 595.28;
const double _kPageHeight = 841.89;
const double _kMargin = 46;
const double _kMaxWidth = _kPageWidth - _kMargin * 2;

/// Builds the PDF bytes. [title] and [subtitle] sit at the top of page one.
Uint8List buildPdf({
  required String title,
  required String subtitle,
  required List<PdfLine> lines,
}) {
  final List<_Page> pages = <_Page>[];
  _Page page = _Page();
  pages.add(page);
  double y = _kPageHeight - _kMargin;

  void write(String text, double size, bool bold, {double spaceBefore = 0}) {
    final double lineHeight = size * 1.5;
    if (y - lineHeight < _kMargin + 24) {
      page = _Page();
      pages.add(page);
      y = _kPageHeight - _kMargin;
    }
    y -= spaceBefore;
    y -= lineHeight;
    page.ops.add(
      'BT /${bold ? 'F2' : 'F1'} ${_num(size)} Tf '
      '1 0 0 1 ${_num(_kMargin)} ${_num(y + size * 0.35)} Tm '
      '(${_escape(text)}) Tj ET',
    );
  }

  write(pdfSafe(title), 20, true);
  if (subtitle.trim().isNotEmpty) write(pdfSafe(subtitle), 11, false);

  for (final PdfLine line in lines) {
    final List<String> parts = wrap(pdfSafe(line.text), line.size, line.bold);
    for (int i = 0; i < parts.length; i++) {
      // The gap belongs before the first wrapped row only.
      write(parts[i], line.size, line.bold, spaceBefore: i == 0 ? line.spaceBefore : 0);
    }
  }

  for (int i = 0; i < pages.length; i++) {
    pages[i].ops.add(
      'BT /F1 8 Tf 1 0 0 1 ${_num(_kMargin)} ${_num(_kMargin - 14)} Tm '
      '(${_escape('GymFi - page ${i + 1} of ${pages.length}')}) Tj ET',
    );
  }

  return _serialise(pages);
}

/// Greedy word wrap using Helvetica's average advance (≈0.5 em).
List<String> wrap(String text, double size, bool bold) {
  if (text.isEmpty) return <String>[''];
  final double average = size * (bold ? 0.56 : 0.5);
  final int maxChars = (_kMaxWidth / average).floor().clamp(20, 200);
  final List<String> out = <String>[];
  for (final String paragraph in text.split('\n')) {
    if (paragraph.isEmpty) {
      out.add('');
      continue;
    }
    final List<String> words = paragraph.split(RegExp(r'\s+'));
    String current = '';
    for (final String word in words) {
      final String candidate = current.isEmpty ? word : '$current $word';
      if (candidate.length > maxChars && current.isNotEmpty) {
        out.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }
    out.add(current);
  }
  return out;
}

/// Maps the punctuation the app uses onto Latin-1 so the base fonts can draw it.
String pdfSafe(String input) {
  const Map<String, String> replacements = <String, String>{
    '—': '-',
    '–': '-',
    '·': '-',
    '’': "'",
    '‘': "'",
    '“': '"',
    '”': '"',
    '×': 'x',
    '→': '->',
    '′': "'",
    '″': '"',
    '°': ' deg',
    '…': '...',
    '≤': '<=',
    '≥': '>=',
    '✓': 'v',
  };
  final StringBuffer buffer = StringBuffer();
  for (final int rune in input.runes) {
    final String char = String.fromCharCode(rune);
    final String? mapped = replacements[char];
    if (mapped != null) {
      buffer.write(mapped);
    } else if (rune >= 32 && rune <= 255) {
      buffer.writeCharCode(rune);
    } else if (rune == 10) {
      buffer.write('\n');
    } else {
      buffer.write('?');
    }
  }
  return buffer.toString();
}

String _escape(String value) {
  final String safe = pdfSafe(value);
  return safe
      .replaceAll('\\', r'\\')
      .replaceAll('(', r'\(')
      .replaceAll(')', r'\)');
}

String _num(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2);
}

class _Page {
  final List<String> ops = <String>[];
}

Uint8List _serialise(List<_Page> pages) {
  final List<String> objects = <String>[];
  void add(String body) => objects.add(body);

  final int pageCount = pages.length;
  final int firstPage = 5;
  add('<< /Type /Catalog /Pages 2 0 R >>');
  add('<< /Type /Pages /Kids [${<String>[
    for (int i = 0; i < pageCount; i++) '${firstPage + i * 2} 0 R',
  ].join(' ')}] /Count $pageCount >>');
  add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
  add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>');

  for (int i = 0; i < pageCount; i++) {
    final int contentId = firstPage + i * 2 + 1;
    add(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${_num(_kPageWidth)} ${_num(_kPageHeight)}] '
      '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentId 0 R >>',
    );
    final String stream = pages[i].ops.join('\n');
    add('<< /Length ${latin1.encode(stream).length} >>\nstream\n$stream\nendstream');
  }

  final BytesBuilder bytes = BytesBuilder(copy: false);
  bytes.add(latin1.encode('%PDF-1.4\n%\u00E2\u00E3\u00CF\u00D3\n'));
  final List<int> offsets = <int>[0];
  for (int i = 0; i < objects.length; i++) {
    offsets.add(bytes.length);
    bytes.add(latin1.encode('${i + 1} 0 obj\n${objects[i]}\nendobj\n'));
  }
  final int xref = bytes.length;
  final StringBuffer table = StringBuffer('xref\n0 ${objects.length + 1}\n');
  table.write('0000000000 65535 f \n');
  for (int i = 1; i < offsets.length; i++) {
    table.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
  }
  bytes.add(
    latin1.encode(
      '${table}trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    ),
  );
  return bytes.takeBytes();
}
