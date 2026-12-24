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
import '../widgets/progress_photo_image.dart';
import '../widgets/stats_ui.dart';
import 'photo_viewer.dart';

/// The progress gallery from the reference: every photo, three across, grouped
/// under the month it was taken, with a date search on top.
class ProgressGalleryPage extends StatefulWidget {
  const ProgressGalleryPage({super.key, this.picking = false});

  /// True when the gallery opened to choose one photo for the share card: a
  /// tap returns the photo instead of opening the album.
  final bool picking;

  @override
  State<ProgressGalleryPage> createState() => _ProgressGalleryPageState();
}

class _ProgressGalleryPageState extends State<ProgressGalleryPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openAlbum(List<ProgressPhoto> photos, int index) {
    Navigator.of(context).push(
      statsPageRoute<void>(
        PhotoViewerPage(
          photoIds: <String>[
            for (final ProgressPhoto photo in photos) photo.id,
          ],
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final List<ProgressPhoto> all = state.photosNewestFirst;
    final List<ProgressPhoto> photos = _query.trim().isEmpty
        ? all
        : all
              .where(
                (ProgressPhoto photo) => dateMatchesQuery(photo.date, _query),
              )
              .toList(growable: false);

    final Map<String, int> positions = <String, int>{
      for (int i = 0; i < photos.length; i++) photos[i].id: i,
    };
    final List<MapEntry<String, List<ProgressPhoto>>> months =
        <MapEntry<String, List<ProgressPhoto>>>[];
    for (final ProgressPhoto photo in photos) {
      final String key = monthKeyOf(photo.date);
      if (months.isEmpty || months.last.key != key) {
        months.add(
          MapEntry<String, List<ProgressPhoto>>(key, <ProgressPhoto>[]),
        );
      }
      months.last.value.add(photo);
    }

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 576),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Row(
                    children: <Widget>[
                      RoundIconButton(
                        key: const ValueKey<String>('gallery-back'),
                        icon: Icons.chevron_left_rounded,
                        iconSize: 20,
                        size: 40,
                        radius: 20,
                        background: statsInset(p),
                        color: p.foreground,
                        border: false,
                        tooltip: 'Back to progress',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            widget.picking
                                ? 'Pick a photo'
                                : 'Progress Gallery',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title(20, p.foreground, spacing: -0.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 40, height: 40),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: StatsSearchField(
                    controller: _search,
                    hint: 'Search a date, e.g. Dec 11',
                    height: 44,
                    radius: 14,
                    filled: true,
                    onChanged: (String value) => setState(() => _query = value),
                  ),
                ),
                Expanded(
                  child: photos.isEmpty
                      ? _EmptyGallery(hasQuery: _query.trim().isNotEmpty)
                      : CustomScrollView(
                          slivers: <Widget>[
                            for (final MapEntry<String, List<ProgressPhoto>>
                                month
                                in months) ...<Widget>[
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    10,
                                    16,
                                    6,
                                  ),
                                  child: StatsLabel(
                                    monthTitle(parseDateKey('${month.key}-01')),
                                  ),
                                ),
                              ),
                              SliverGrid(
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 3,
                                      mainAxisSpacing: 3,
                                      crossAxisSpacing: 3,
                                      childAspectRatio: 1,
                                    ),
                                delegate: SliverChildBuilderDelegate((
                                  BuildContext context,
                                  int index,
                                ) {
                                  final ProgressPhoto photo =
                                      month.value[index];
                                  final String date = photoDateLabel(
                                    parseDateKey(photo.date),
                                  );
                                  return Semantics(
                                    button: true,
                                    label: widget.picking
                                        ? 'Use the photo from $date'
                                        : 'Photo, $date',
                                    child: GestureDetector(
                                      key: ValueKey<String>(
                                        'gallery-tile-${photo.id}',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => widget.picking
                                          ? Navigator.of(context).pop(photo)
                                          : _openAlbum(
                                              photos,
                                              positions[photo.id]!,
                                            ),
                                      child: ProgressPhotoImage(
                                        photo: photo,
                                        radius: 4,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  );
                                }, childCount: month.value.length),
                              ),
                            ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 28),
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

class _EmptyGallery extends StatelessWidget {
  const _EmptyGallery({required this.hasQuery});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: hasQuery ? Icons.search_off_rounded : Icons.photo_library_outlined,
      text: hasQuery ? 'No photos on that date' : 'No photos yet',
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
    );
  }
}
