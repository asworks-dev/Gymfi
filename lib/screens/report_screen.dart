// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/file_save.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/mini_pdf.dart';
import '../util/report_data.dart';
import '../util/training_stats.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/month_calendar.dart';

/// Report builder: choose what to include and the period, preview the numbers,
/// then export a PDF, copy Markdown or save CSV. Nutrition section reads the
/// same Fuel log the dashboard uses, so the coach and dietitian views agree.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  ReportKind _kind = ReportKind.summary;
  int _preset = 30;
  late DateTime _from =
      startOfDay(DateTime.now()).subtract(const Duration(days: 29));
  late DateTime _to = startOfDay(DateTime.now());
  bool _busy = false;

  void _setPreset(int days) {
    setState(() {
      _preset = days;
      _to = startOfDay(DateTime.now());
      _from = _to.subtract(Duration(days: days - 1));
    });
  }

  Future<void> _pickCustom() async {
    final (DateTime, DateTime)? picked = await showAppSheet<(DateTime, DateTime)>(
      context: context,
      builder: (BuildContext _) => _RangeSheet(from: _from, to: _to),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _preset = 0;
      _from = picked.$1;
      _to = picked.$2;
    });
  }

  ReportData _data(AppState state) => ReportData.build(
        kind: _kind,
        from: _from,
        to: _to,
        workoutLogs: state.workoutLogs,
        foodLogs: state.logs,
        weights: state.weightEntries,
        settings: state.settings,
      );

  String _stem(ReportData data) =>
      'gymfi-${data.kind.name}-${dateKeyOf(DateTime.now())}';

  Future<void> _exportPdf(AppState state) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ReportData data = _data(state);
      final bool saved = await saveBytes(
        fileName: '${_stem(data)}.pdf',
        bytes: buildPdf(
          title: data.pdfTitle,
          subtitle: 'Period: ${data.periodLabel}',
          lines: data.pdfLines(),
        ),
        mimeType: 'application/pdf',
        dialogTitle: 'Save GymFi report',
      );
      if (!mounted) return;
      showToast(context, saved ? 'PDF SAVED' : 'EXPORT CANCELLED');
    } catch (_) {
      if (mounted) showToast(context, 'COULD NOT SAVE THE PDF');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv(AppState state) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ReportData data = _data(state);
      final bool saved = await saveBytes(
        fileName: '${_stem(data)}.csv',
        bytes: Uint8List.fromList(utf8.encode(data.csv())),
        mimeType: 'text/csv',
        dialogTitle: 'Save GymFi report',
      );
      if (!mounted) return;
      showToast(context, saved ? 'CSV SAVED' : 'EXPORT CANCELLED');
    } catch (_) {
      if (mounted) showToast(context, 'COULD NOT SAVE THE CSV');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyMarkdown(AppState state) async {
    final ReportData data = _data(state);
    await Clipboard.setData(ClipboardData(text: data.markdown()));
    if (!mounted) return;
    showToast(context, 'MARKDOWN COPIED');
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final ReportData data = _data(state);
    final int days = _to.difference(_from).inDays + 1;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: CenteredBody(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                child: Row(
                  children: <Widget>[
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                      size: 38,
                      iconSize: 19,
                      radius: 13,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('REPORT', style: T.display(20, p.foreground, spacing: -0.6)),
                          const SizedBox(height: 3),
                          Text(
                            'SUMMARY · TRAINING · NUTRITION',
                            style: T.label(7.5, p.slateMuted, spacing: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final ReportKind kind in ReportKind.values) ...<Widget>[
                        _KindRow(
                          kind: kind,
                          selected: _kind == kind,
                          onTap: () => setState(() => _kind = kind),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          for (final int preset in <int>[7, 30, 90]) ...<Widget>[
                            Expanded(
                              child: _Chip(
                                key: ValueKey<String>('report-range-$preset'),
                                label: '$preset days',
                                selected: _preset == preset,
                                onTap: () => _setPreset(preset),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: _Chip(
                              key: const ValueKey<String>('report-custom'),
                              label: 'Custom',
                              selected: _preset == 0,
                              onTap: _pickCustom,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _pickCustom,
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.isDark ? p.subCard : Colors.white.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.hairline),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.calendar_month_rounded,
                                  size: 14, color: p.slateMuted),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  dateRangeLabel(_from, _to).toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.label(8, p.foreground, spacing: 0.9),
                                ),
                              ),
                              Text('$days DAYS',
                                  style: T.label(7, p.slateMuted, spacing: 0.8)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GymCard(
                        radius: 20,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text('AT A GLANCE',
                                    style: T.label(8.5, p.slateMuted, spacing: 2)),
                                const Spacer(),
                                Text(reportKindLabel(_kind).toUpperCase(),
                                    style: T.label(7, p.primary, spacing: 0.9)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (data.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 18),
                                child: Text(
                                  'NOTHING IN THIS PERIOD YET.',
                                  textAlign: TextAlign.center,
                                  style: T.label(8, p.slateMuted, spacing: 1.2),
                                ),
                              )
                            else
                              LayoutBuilder(
                                builder: (BuildContext context, BoxConstraints c) {
                                  final double width = (c.maxWidth - 8) / 2;
                                  return Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      for (final (String label, String value) in data.highlights)
                                        SizedBox(
                                          width: width,
                                          child: Container(
                                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                                            decoration: BoxDecoration(
                                              color: p.isDark ? p.subCard : p.field,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(
                                                  label.toUpperCase(),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: T.label(6.5, p.slateMuted, spacing: 0.8),
                                                ),
                                                const SizedBox(height: 3),
                                                FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  alignment: Alignment.centerLeft,
                                                  child: Text(value,
                                                      style: T.number(14, p.foreground)),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 160),
                        opacity: _busy ? 0.5 : 1,
                        child: PrimaryButton(
                          key: const ValueKey<String>('report-pdf'),
                          label: 'Export PDF',
                          icon: Icons.picture_as_pdf_rounded,
                          height: 52,
                          onPressed: _busy ? null : () => _exportPdf(state),
                        ),
                      ),
                      const SizedBox(height: 10),
                      GlassButton(
                        key: const ValueKey<String>('report-markdown'),
                        label: 'Copy Markdown',
                        icon: Icons.copy_rounded,
                        height: 48,
                        onPressed: _busy ? null : () => _copyMarkdown(state),
                      ),
                      const SizedBox(height: 10),
                      GlassButton(
                        key: const ValueKey<String>('report-csv'),
                        label: 'Export CSV',
                        icon: Icons.table_chart_outlined,
                        height: 48,
                        onPressed: _busy ? null : () => _exportCsv(state),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'THE TRAINING SECTION LISTS EVERY SET FOR A COACH. '
                        'THE NUTRITION SECTION USES YOUR FUEL LOG AND GOALS.',
                        textAlign: TextAlign.center,
                        style: T.label(7, p.slateMuted, spacing: 1).copyWith(height: 1.8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow({required this.kind, required this.selected, required this.onTap});

  final ReportKind kind;
  final bool selected;
  final VoidCallback onTap;

  static IconData _icon(ReportKind kind) => switch (kind) {
        ReportKind.summary => Icons.insights_rounded,
        ReportKind.training => Icons.fitness_center_rounded,
        ReportKind.nutrition => Icons.restaurant_rounded,
        ReportKind.full => Icons.folder_open_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey<String>('report-kind-${kind.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? p.primary.withValues(alpha: 0.1)
                : p.isDark
                    ? p.subCard
                    : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? p.primary : p.hairline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? p.primary.withValues(alpha: 0.16) : p.subCard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _icon(kind),
                  size: 17,
                  color: selected ? p.primary : p.slateSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      reportKindLabel(kind).toUpperCase(),
                      style: T.label(
                        9,
                        selected ? p.primary : p.foreground,
                        spacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      reportKindHint(kind).toUpperCase(),
                      maxLines: 2,
                      style: T.label(6.5, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_rounded, size: 17, color: p.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.primary : p.subCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? p.primary : p.hairline),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label.toUpperCase(),
            style: T.label(7.5, selected ? p.onPrimary : p.slateMuted, spacing: 0.8),
          ),
        ),
      ),
    );
  }
}

/// Start/end picker built from the same month grid the history page uses.
class _RangeSheet extends StatefulWidget {
  const _RangeSheet({required this.from, required this.to});

  final DateTime from;
  final DateTime to;

  @override
  State<_RangeSheet> createState() => _RangeSheetState();
}

class _RangeSheetState extends State<_RangeSheet> {
  late DateTime _month;
  DateTime? _start;
  DateTime? _end;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.to.year, widget.to.month);
    _start = widget.from;
    _end = widget.to;
  }

  void _tap(DateTime day) {
    setState(() {
      // A new pair starts after a finished one, or by picking earlier than the
      // current start. Otherwise the tapped day closes the range.
      if (_end != null || (_start != null && day.isBefore(_start!))) {
        _start = day;
        _end = null;
      } else {
        _end = day;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final DateTime? start = _start;
    final DateTime end = _end ?? start ?? DateTime.now();
    return SheetFrame(
      title: 'Custom range',
      subtitle: 'Pick the first day, then the last',
      onClose: () => Navigator.of(context).pop(),
      footer: PrimaryButton(
        label: 'Apply',
        onPressed:
            start == null ? null : () => Navigator.of(context).pop((start, end)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              RoundIconButton(
                icon: Icons.chevron_left_rounded,
                size: 32,
                iconSize: 17,
                radius: 11,
                onTap: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
              ),
              Expanded(
                child: Text(
                  monthTitle(_month).toUpperCase(),
                  textAlign: TextAlign.center,
                  style: T.title(13, p.foreground),
                ),
              ),
              RoundIconButton(
                icon: Icons.chevron_right_rounded,
                size: 32,
                iconSize: 17,
                radius: 11,
                onTap: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MonthCalendar(
            month: _month,
            start: _start,
            end: _end,
            onTapDay: _tap,
          ),
          const SizedBox(height: 12),
          Text(
            '${dateRangeLabel(start ?? end, end).toUpperCase()} · '
            '${end.difference(start ?? end).inDays + 1} DAYS',
            textAlign: TextAlign.center,
            style: T.label(8, p.slateMuted, spacing: 1),
          ),
        ],
      ),
    );
  }
}
