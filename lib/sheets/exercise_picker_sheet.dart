// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/exercise_catalog.dart';
import '../models/catalog_exercise.dart';
import '../services/photo_store.dart';
import '../util/media.dart';
import '../widgets/demo_video.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/exercise_art.dart';

/// Opens the library picker and returns the chosen exercise, or null.
Future<CatalogExercise?> showExercisePicker(
  BuildContext context, {
  bool replacing = false,
}) {
  return showAppSheet<CatalogExercise>(
    context: context,
    builder: (BuildContext _) => ExercisePickerSheet(replacing: replacing),
  );
}

/// The bundled library plus the user's own exercises, with a search field, a
/// body-part row, an equipment row and a favourites filter.
class ExercisePickerSheet extends StatefulWidget {
  const ExercisePickerSheet({super.key, this.replacing = false});

  final bool replacing;

  @override
  State<ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<ExercisePickerSheet> {
  final TextEditingController _search = TextEditingController();
  List<CatalogExercise> _library = ExerciseCatalog.loaded;
  String _query = '';
  String? _group;
  String? _equipment;
  bool _favouritesOnly = false;

  @override
  void initState() {
    super.initState();
    if (_library.isEmpty) {
      ExerciseCatalog.load().then((List<CatalogExercise> list) {
        if (mounted) setState(() => _library = list);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _createCustom(AppState state) async {
    final CatalogExercise? created = await showAppSheet<CatalogExercise>(
      context: context,
      builder: (BuildContext _) => CustomExerciseSheet(unit: state.settings.unit),
    );
    if (created == null || !mounted) return;
    state.addCustomExercise(created);
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final List<CatalogExercise> pool = <CatalogExercise>[
      ...state.customExercises,
      ..._library,
    ];
    final List<CatalogExercise> list = filterExercises(
      pool,
      query: _query,
      group: _group,
      equipment: _equipment,
      favouritesOnly: _favouritesOnly,
      favourites: state.favouriteExercises,
    );
    final bool loading = pool.isEmpty;

    return SheetFrame(
      title: widget.replacing ? 'Replace exercise' : 'Add exercise',
      subtitle: loading ? 'Loading library' : '${list.length} of ${pool.length} exercises',
      onClose: () => Navigator.of(context).pop(),
      scrollBody: false,
      bodyPadding: EdgeInsets.zero,
      footer: GlassButton(
        label: 'Create custom exercise',
        icon: Icons.add_rounded,
        height: 50,
        onPressed: () => _createCustom(state),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: AppField(
              controller: _search,
              hint: 'Search ${pool.length} exercises',
              autofocus: false,
              onChanged: (String value) => setState(() => _query = value),
              prefix: Icon(Icons.search_rounded, size: 18, color: p.slateMuted),
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close_rounded, size: 17, color: p.slateMuted),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                for (final String group in kMuscleGroups) ...<Widget>[
                  ChipButton(
                    label: group,
                    active: _group == group,
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    onTap: () => setState(() => _group = _group == group ? null : group),
                  ),
                  const SizedBox(width: 7),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                ChipButton(
                  label: 'Favourites',
                  active: _favouritesOnly,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  onTap: () => setState(() => _favouritesOnly = !_favouritesOnly),
                ),
                const SizedBox(width: 7),
                for (final String gear in kEquipmentFilters) ...<Widget>[
                  ChipButton(
                    label: gear,
                    active: _equipment == gear,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    onTap: () => setState(() => _equipment = _equipment == gear ? null : gear),
                  ),
                  const SizedBox(width: 7),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: loading
                ? Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: p.primary),
                    ),
                  )
                : list.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    text: 'No exercise matches these filters',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    itemCount: list.length,
                    itemBuilder: (BuildContext context, int index) =>
                        _PickerRow(
                      exercise: list[index],
                      favourite: state.favouriteExercises.contains(list[index].id),
                      onFavourite: () => state.toggleFavourite(list[index].id),
                      onTap: () => Navigator.of(context).pop(list[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.exercise,
    required this.favourite,
    required this.onFavourite,
    required this.onTap,
  });

  final CatalogExercise exercise;
  final bool favourite;
  final VoidCallback onFavourite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('picker-${exercise.id}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 46,
                  child: ExerciseArt(slug: exercise.art, height: 46, radius: 13),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        exercise.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(13, p.foreground),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${muscleLabelOf(exercise.primary).toUpperCase()} · ${exercise.equipment.toUpperCase()}${exercise.custom ? ' · CUSTOM' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(7.5, p.slateMuted, spacing: 1),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onFavourite,
                  child: Semantics(
                    button: true,
                    label: favourite ? 'Remove from favourites' : 'Add to favourites',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: Icon(
                        favourite ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 21,
                        color: favourite ? p.chartOrange : p.slateMuted,
                      ),
                    ),
                  ),
                ),
                Icon(Icons.add_circle_outline_rounded, size: 21, color: p.primary),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Form for an exercise the library does not have. Returns the new entry.
class CustomExerciseSheet extends StatefulWidget {
  const CustomExerciseSheet({super.key, required this.unit});

  final String unit;

  @override
  State<CustomExerciseSheet> createState() => _CustomExerciseSheetState();
}

class _CustomExerciseSheetState extends State<CustomExerciseSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _steps = TextEditingController();
  final TextEditingController _link = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  String _mode = 'reps';
  String _muscle = 'chest';
  String _equipment = 'Barbell';
  String _demo = '';
  bool _advanced = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _steps.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _pickDemo() async {
    final PhotoStore photos = AppScope.read(context).photos;
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 82,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      final String raw = file.path.split('.').last.toLowerCase();
      final String ext = <String>['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(raw)
          ? raw
          : 'jpg';
      final String stored = await photos.store(bytes, ext);
      if (!mounted) return;
      setState(() => _demo = stored);
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not add that image');
    }
  }

  /// Picks a clip from the device, the way GymMane's new-exercise form does.
  Future<void> _pickVideo() async {
    final PhotoStore photos = AppScope.read(context).photos;
    try {
      final XFile? file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 45),
      );
      if (file == null) return;
      // The browser keeps media in local storage, which is small; a device
      // keeps a file and can take a longer clip.
      final int limit = isWebBuild ? 2 * 1024 * 1024 : 30 * 1024 * 1024;
      if (await file.length() > limit) {
        if (!mounted) return;
        showToast(
          context,
          isWebBuild
              ? 'Keep the clip under 2 MB in the browser'
              : 'Keep the clip under 30 MB',
        );
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      final String raw = file.path.split('.').last.toLowerCase();
      final String ext =
          <String>['mp4', 'mov', 'm4v', 'webm'].contains(raw) ? raw : 'mp4';
      final String stored = await photos.storeVideo(bytes, ext);
      if (!mounted) return;
      setState(() => _demo = stored);
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not add that video');
    }
  }

  void _save() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the exercise a name');
      return;
    }
    final List<String> steps = _steps.text
        .split('\n')
        .map((String line) => line.trim())
        .where((String line) => line.isNotEmpty)
        .toList(growable: false);
    final String link = _link.text.trim();
    Navigator.of(context).pop(
      CatalogExercise(
        id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        primary: _muscle,
        equipment: _equipment,
        difficulty: 'Custom',
        mode: _mode,
        steps: steps,
        demo: _demo.isNotEmpty ? _demo : link,
        custom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;

    return SheetFrame(
      title: 'New exercise',
      subtitle: 'Adds to your library',
      onClose: () => Navigator.of(context).pop(),
      footer: PrimaryButton(
        label: 'Create exercise',
        icon: Icons.check_rounded,
        height: 54,
        fontSize: 10.5,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FieldLabel('Name'),
          const SizedBox(height: 8),
          AppField(
            controller: _name,
            hint: 'e.g. Landmine press',
            autofocus: true,
            textCapitalization: TextCapitalization.words,
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!, style: T.label(8.5, p.danger, spacing: 0.6)),
          ],
          const SizedBox(height: 18),
          const FieldLabel('Log by'),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final (String mode, String label, IconData icon) in <(String, String, IconData)>[
                ('reps', 'Reps', Icons.repeat_rounded),
                ('time', 'Time', Icons.timer_outlined),
                ('distance', 'Distance', Icons.straighten_rounded),
              ]) ...<Widget>[
                Expanded(
                  child: _ModeTile(
                    key: ValueKey<String>('custom-mode-$mode'),
                    label: label,
                    icon: icon,
                    active: _mode == mode,
                    onTap: () => setState(() => _mode = mode),
                  ),
                ),
                if (mode != 'distance') const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const FieldLabel('What muscle is it'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: <Widget>[
              for (final String id in kMuscleGroupMembers) ...<Widget>[
                ChipButton(
                  label: muscleLabelOf(id),
                  active: _muscle == id,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  onTap: () => setState(() => _muscle = id),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const FieldLabel('What equipment'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: <Widget>[
              for (final String gear in kEquipmentFilters) ...<Widget>[
                ChipButton(
                  label: gear,
                  active: _equipment == gear,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  onTap: () => setState(() => _equipment = gear),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                InkWell(
                  key: const ValueKey<String>('custom-advanced'),
                  onTap: () => setState(() => _advanced = !_advanced),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.tune_rounded, size: 16, color: p.primary),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'ADVANCED',
                            style: T.label(9, p.foreground, spacing: 1.5),
                          ),
                        ),
                        Text(
                          'OPTIONAL',
                          style: T.label(7.5, p.slateMuted, spacing: 0.9),
                        ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: _advanced ? 0.5 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: p.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 200),
                  sizeCurve: Curves.easeOutCubic,
                  crossFadeState: _advanced
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'HOW TO · ONE STEP PER LINE',
                          style: T.label(7.5, p.slateMuted, spacing: 1.1),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey<String>('custom-how-to'),
                          controller: _steps,
                          minLines: 3,
                          maxLines: 6,
                          style: T.body(12.5, p.foreground, height: 1.4),
                          cursorColor: p.primary,
                          decoration: InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: p.isDark ? p.field : Colors.white,
                            hintText: 'Set your feet, brace, press the bar up',
                            hintStyle: T.body(12, p.slateMuted),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: p.hairline),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: p.primary.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'DEMO · IMAGE, GIF, VIDEO OR LINK',
                          style: T.label(7.5, p.slateMuted, spacing: 1.1),
                        ),
                        const SizedBox(height: 8),
                        if (_demo.isNotEmpty)
                          Stack(
                            children: <Widget>[
                              if (isVideoDemo(_demo))
                                DemoVideo(src: _demo, height: 120, radius: 14)
                              else
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image(
                                    image: AppScope.read(context).photos.image(_demo),
                                    height: 120,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: RoundIconButton(
                                  key: const ValueKey<String>('custom-demo-clear'),
                                  icon: Icons.close_rounded,
                                  onTap: () => setState(() => _demo = ''),
                                  size: 28,
                                  iconSize: 14,
                                  radius: 9,
                                  background: p.sheet,
                                  color: p.slateSecondary,
                                  border: false,
                                ),
                              ),
                            ],
                          )
                        else ...<Widget>[
                          AppField(
                            key: const ValueKey<String>('custom-demo-link'),
                            controller: _link,
                            hint: 'Paste a video or GIF link',
                          ),
                          const SizedBox(height: 8),
                          GlassButton(
                            key: const ValueKey<String>('custom-demo-pick'),
                            label: 'Pick an image or GIF',
                            icon: Icons.image_outlined,
                            height: 42,
                            onPressed: _pickDemo,
                          ),
                          const SizedBox(height: 8),
                          GlassButton(
                            key: const ValueKey<String>('custom-demo-video'),
                            label: 'Pick a video from my device',
                            icon: Icons.videocam_outlined,
                            height: 42,
                            onPressed: _pickVideo,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Weight unit: ${state.settings.unit} · sets and targets are set on the day',
            style: T.label(7.5, p.slateMuted, spacing: 0.9),
          ),
        ],
      ),
    );
  }
}

/// A log-by choice with its icon, the way GymMane's new-exercise form shows
/// reps, time and distance.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: active
              ? p.primary.withValues(alpha: 0.1)
              : (p.isDark ? p.subCard : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? p.primary : p.hairline,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: <Widget>[
            Icon(icon, size: 18, color: active ? p.primary : p.slateMuted),
            const SizedBox(height: 5),
            Text(
              label.toUpperCase(),
              style: T.label(7.5, active ? p.primary : p.slateMuted, spacing: 1),
            ),
          ],
        ),
      ),
    );
  }
}

/// The 14 muscle ids in diagram order, for the custom-exercise form.
const List<String> kMuscleGroupMembers = <String>[
  'chest',
  'shoulders',
  'biceps',
  'triceps',
  'forearm',
  'abdomen',
  'obliques',
  'back',
  'lowerback',
  'trapezius',
  'quads',
  'hamstrings',
  'glutes',
  'calves',
];
