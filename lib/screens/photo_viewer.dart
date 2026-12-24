// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/progress_photo.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/progress_photo_image.dart';
import '../widgets/stats_ui.dart';

/// The photo album from the reference: one shot at a time, swipe or arrow to
/// the next, its date above, a note you can read and write, and a remove that
/// returns to the page the album was opened from.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.photoIds,
    required this.initialIndex,
  });

  final List<String> photoIds;
  final int initialIndex;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final PageController _pager;
  final TextEditingController _note = TextEditingController();
  final FocusNode _noteFocus = FocusNode();
  late int _index;
  bool _showNote = false;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _index = widget.photoIds.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.photoIds.length - 1);
    _pager = PageController(initialPage: _index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    _note.text = _photoAt(_index)?.note ?? '';
  }

  @override
  void dispose() {
    _pager.dispose();
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  List<ProgressPhoto> _photos(AppState state) {
    final Map<String, ProgressPhoto> byId = <String, ProgressPhoto>{
      for (final ProgressPhoto photo in state.progressPhotos) photo.id: photo,
    };
    return <ProgressPhoto>[
      for (final String id in widget.photoIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  ProgressPhoto? _photoAt(int index) {
    final List<ProgressPhoto> photos = _photos(AppScope.read(context));
    if (photos.isEmpty) return null;
    return photos[index.clamp(0, photos.length - 1)];
  }

  void _onPageChanged(int index) {
    setState(() {
      _index = index;
      _showNote = false;
    });
    _note.text = _photoAt(index)?.note ?? '';
    _noteFocus.unfocus();
  }

  void _onNoteTap(ProgressPhoto photo) {
    if (photo.note.isEmpty) {
      _noteFocus.requestFocus();
      return;
    }
    setState(() => _showNote = !_showNote);
  }

  void _saveNote(ProgressPhoto photo) {
    final AppState state = AppScope.read(context);
    state.setPhotoNote(photo.id, _note.text);
    _noteFocus.unfocus();
    // The saved words live behind the Note pill; leaving the card open would
    // cover the photo until the page is opened again.
    setState(() => _showNote = false);
    showToast(context, _note.text.trim().isEmpty ? 'Note cleared' : 'Note saved');
  }

  Future<void> _remove(ProgressPhoto photo) async {
    final bool ok = await showConfirmSheet(
      context,
      title: 'Remove this photo?',
      message: 'The photo and its note are deleted from this device. This cannot be undone.',
      confirmLabel: 'Remove photo',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!ok || !mounted) return;
    await AppScope.read(context).deletePhoto(photo.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final List<ProgressPhoto> photos = _photos(state);
    if (photos.isEmpty) {
      return Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              _Header(
                title: 'Photo',
                subtitle: '',
                onBack: () => Navigator.of(context).pop(),
              ),
              const Expanded(
                child: EmptyState(icon: Icons.image_rounded, text: 'Photo not found'),
              ),
            ],
          ),
        ),
      );
    }
    final int index = _index.clamp(0, photos.length - 1);
    final ProgressPhoto current = photos[index];
    final bool hasNote = current.note.isNotEmpty;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 576),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: <Widget>[
                      RoundIconButton(
                        key: const ValueKey<String>('photo-back'),
                        icon: Icons.chevron_left_rounded,
                        iconSize: 20,
                        size: 40,
                        radius: 20,
                        background: statsInset(p),
                        color: p.foreground,
                        border: false,
                        tooltip: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            Text(
                              photoDayLabel(parseDateKey(current.date)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.title(15, p.foreground),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${index + 1} OF ${photos.length}',
                              style: T.label(12, p.slateMuted, spacing: 0.8),
                            ),
                          ],
                        ),
                      ),
                      RoundIconButton(
                        key: const ValueKey<String>('photo-delete'),
                        icon: Icons.delete_outline_rounded,
                        iconSize: 19,
                        size: 40,
                        radius: 20,
                        background: statsInset(p),
                        color: p.danger,
                        border: false,
                        tooltip: 'Remove photo',
                        onTap: () => _remove(current),
                      ),
                    ],
                  ),
                ),
                if (photos.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: Text(
                      'SWIPE FOR MORE',
                      style: T.label(12, p.slateMuted, spacing: 0.9, weight: FontWeight.w800),
                    ),
                  )
                else
                  const SizedBox(height: 12),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      ScrollConfiguration(
                        behavior: const StatsDragScrollBehavior(),
                        child: PageView.builder(
                          key: const ValueKey<String>('photo-pager'),
                          controller: _pager,
                          itemCount: photos.length,
                          onPageChanged: _onPageChanged,
                          itemBuilder: (BuildContext context, int i) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: ProgressPhotoImage(photo: photos[i], radius: 16),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 10,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeOutCubic,
                            transitionBuilder: (
                              Widget child,
                              Animation<double> animation,
                            ) {
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.08),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: _showNote && hasNote
                                ? Container(
                                    key: const ValueKey<String>('photo-note-card'),
                                    constraints: const BoxConstraints(maxWidth: 260),
                                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                                    decoration: BoxDecoration(
                                      color: statsSurface(p),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: statsLine(p)),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: const Color(0xFF0F172A)
                                              .withValues(alpha: p.isDark ? 0.4 : 0.14),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        StatsLabel('Note', color: p.slateMuted),
                                        const SizedBox(height: 5),
                                        Text(
                                          current.note,
                                          style: T.body(
                                            13,
                                            p.foreground,
                                            weight: FontWeight.w600,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey<String>('photo-note-hidden'),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: <Widget>[
                      StatsPill(
                        key: const ValueKey<String>('photo-note-pill'),
                        label: 'Note',
                        icon: hasNote
                            ? Icons.chat_bubble_rounded
                            : Icons.chat_bubble_outline_rounded,
                        onTap: () => _onNoteTap(current),
                      ),
                      const Spacer(),
                      _Position(photos: photos, index: index),
                      const Spacer(),
                      Opacity(
                        opacity: index == 0 ? 0.35 : 1,
                        child: IgnorePointer(
                          ignoring: index == 0,
                          child: RoundIconButton(
                            key: const ValueKey<String>('photo-prev'),
                            icon: Icons.chevron_left_rounded,
                            iconSize: 20,
                            size: 40,
                            radius: 20,
                            background: p.primary.withValues(alpha: 0.10),
                            color: p.primary,
                            border: false,
                            tooltip: 'Previous photo',
                            onTap: () => _pager.previousPage(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Opacity(
                        opacity: index >= photos.length - 1 ? 0.35 : 1,
                        child: IgnorePointer(
                          ignoring: index >= photos.length - 1,
                          child: RoundIconButton(
                            key: const ValueKey<String>('photo-next'),
                            icon: Icons.chevron_right_rounded,
                            iconSize: 20,
                            size: 40,
                            radius: 20,
                            background: p.primary,
                            color: p.onPrimary,
                            border: false,
                            tooltip: 'Next photo',
                            onTap: () => _pager.nextPage(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: statsInset(p),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(
                            child: TextField(
                              key: const ValueKey<String>('photo-note-input'),
                              controller: _note,
                              focusNode: _noteFocus,
                              cursorColor: p.primary,
                              textInputAction: TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              onSubmitted: (String _) => _saveNote(current),
                              style: T.body(14, p.foreground, weight: FontWeight.w600),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Add a note…',
                                hintStyle: T.body(
                                  14,
                                  p.slateMuted,
                                  weight: FontWeight.w600,
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 84,
                        child: PrimaryButton(
                          key: const ValueKey<String>('photo-note-save'),
                          label: 'Save',
                          height: 48,
                          radius: 16,
                          fontSize: 10,
                          spacing: 0.8,
                          onPressed: () => _saveNote(current),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Position extends StatelessWidget {
  const _Position({required this.photos, required this.index});

  final List<ProgressPhoto> photos;
  final int index;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    if (photos.length > 7) {
      return Text(
        '${index + 1} / ${photos.length}',
        style: T.label(11, p.slateMuted, spacing: 0.6, weight: FontWeight.w800),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < photos.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == index ? p.primary : p.slateMuted.withValues(alpha: 0.35),
              ),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: <Widget>[
          RoundIconButton(
            icon: Icons.chevron_left_rounded,
            iconSize: 20,
            size: 40,
            radius: 20,
            background: statsInset(p),
            color: p.foreground,
            border: false,
            tooltip: 'Back',
            onTap: onBack,
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                Text(title, style: T.title(15, p.foreground)),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(subtitle, style: T.label(12, p.slateMuted, spacing: 0.8)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 40, height: 40),
        ],
      ),
    );
  }
}
