// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../models/ai_chat.dart';
import '../models/json_helpers.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'common.dart';

/// A panel under an assistant message that shows what a tool found or changed:
/// food matches, a barcode result, the day's macros, Vault foods, a recipe or
/// the week's training numbers.
class AiArtifactCard extends StatelessWidget {
  const AiArtifactCard({
    super.key,
    required this.artifact,
    this.onLogProposal,
  });

  final AiArtifact artifact;

  /// Writes a previewed meal once. Null keeps the card read-only.
  final VoidCallback? onLogProposal;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final (IconData icon, String label, Color tint) = _look(artifact.kind, p);
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? p.subCard : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: p.foreground.withValues(alpha: p.isDark ? 0.0 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
            child: Row(
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tint.withValues(alpha: 0.22)),
                  ),
                  child: Icon(icon, size: 16, color: tint),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: T.label(7.5, tint, spacing: 1.4),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        artifact.title.isEmpty ? label : artifact.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.title(12, p.foreground),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            child: _body(context, p, tint),
          ),
        ],
      ),
    );
  }

  (IconData, String, Color) _look(String kind, AppColors p) {
    return switch (kind) {
      'foods' => (Icons.restaurant_rounded, 'FOOD DATABASE', p.chartOrange),
      'proposed' => (Icons.playlist_add_check_rounded, 'READY TO LOG', p.chartGreen),
      'barcode' => (Icons.qr_code_scanner_rounded, 'BARCODE', p.chartOrange),
      'logged' => (Icons.check_circle_rounded, 'DIARY', p.chartGreen),
      'logs' => (Icons.list_alt_rounded, 'DIARY', p.primary),
      'summary' => (Icons.pie_chart_rounded, 'DAY SUMMARY', p.chartOrange),
      'vault' => (Icons.storage_rounded, 'VAULT', p.primary),
      'vault_item' => (Icons.bookmark_added_rounded, 'VAULT', p.chartGreen),
      'recipes' => (Icons.menu_book_rounded, 'FLAVOR VAULT', p.chartGreen),
      'recipe' => (Icons.restaurant_menu_rounded, 'FLAVOR VAULT', p.chartGreen),
      'profile' => (Icons.insights_rounded, 'YOUR WEEK', p.primary),
      _ => (Icons.auto_awesome_rounded, 'GYMFI AI', p.primary),
    };
  }

  Widget _body(BuildContext context, AppColors p, Color tint) {
    final Map<String, dynamic> data = artifact.data;
    switch (artifact.kind) {
      case 'foods':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _foodList(p, jMapList(data['items']), tint),
            if (jMapList(data['vault_matches']).isNotEmpty ||
                jMapList(data['recipe_matches']).isNotEmpty) ...<Widget>[
              const SizedBox(height: 7),
              _note(
                p,
                'ALSO MATCHED ${jMapList(data['vault_matches']).length} VAULT '
                'FOODS AND ${jMapList(data['recipe_matches']).length} RECIPES.',
              ),
            ],
          ],
        );
      case 'proposed':
        return _proposed(p, data, tint);
      case 'barcode':
        final Map<String, dynamic> item = jMap(data['item']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _foodList(p, <Map<String, dynamic>>[if (item.isNotEmpty) item], tint),
            if (jStr(data['barcode']).isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              _note(p, 'Barcode ${jStr(data['barcode'])} · ${jStr(data['source'])}'),
            ],
          ],
        );
      case 'logged':
        return _logged(p, data, tint);
      case 'logs':
        return _logs(p, data, tint);
      case 'summary':
        return _summary(p, data);
      case 'vault':
        return _vaultList(p, jMapList(data['items']), tint);
      case 'vault_item':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _vaultList(
              p,
              <Map<String, dynamic>>[jMap(data['item'])],
              tint,
            ),
            const SizedBox(height: 10),
            _savedNote(p, 'SAVED TO VAULT', tint),
          ],
        );
      case 'recipes':
        return _recipeList(p, jMapList(data['items']), tint);
      case 'recipe':
        return _recipe(p, data, tint);
      case 'profile':
        return _profile(p, data);
      default:
        return _note(p, artifact.title);
    }
  }

  // ---------------------------------------------------------------------------
  // Lists
  // ---------------------------------------------------------------------------

  Widget _foodList(
    AppColors p,
    List<Map<String, dynamic>> items,
    Color tint,
  ) {
    if (items.isEmpty) return _note(p, 'No global database match.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items.take(4))
          _row(
            p,
            title: jStr(item['name'], 'Food'),
            subtitle: _per100(item),
            value: '${_num(jMap(item['per_100g'])['calories'])} kcal',
            valueTint: p.foreground,
            detail: '${_num(jMap(item['per_100g'])['protein'])} g P · '
                '${_num(jMap(item['per_100g'])['carbs'])} g C · '
                '${_num(jMap(item['per_100g'])['fats'])} g F',
            trailing: jStr(item['source']).isEmpty ? null : jStr(item['source']),
          ),
        if (items.length > 4) _note(p, '+${items.length - 4} more matches'),
      ],
    );
  }

  String _per100(Map<String, dynamic> item) {
    final List<Map<String, dynamic>> measures = jMapList(item['measures']);
    if (measures.isEmpty) return 'PER 100 G';
    final Map<String, dynamic> measure = measures.first;
    return '${_num(measure['grams'])} G ${jStr(measure['label']).toUpperCase()}';
  }

  Widget _proposed(AppColors p, Map<String, dynamic> data, Color tint) {
    final List<Map<String, dynamic>> items = jMapList(data['items']);
    if (items.isEmpty) return _note(p, 'No foods in this meal.');
    double calories = 0;
    for (final Map<String, dynamic> item in items) {
      calories += _n(item['calories']);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items.take(8))
          _row(
            p,
            title: jStr(item['name'], 'Food'),
            subtitle:
                '${_num(item['amount'])} ${jStr(item['amountType']).toUpperCase()}'
                    .trim(),
            value: '${_num(item['calories'])} kcal',
            detail: '${_num(item['protein'])} g P · '
                '${_num(item['carbs'])} g C · ${_num(item['fats'])} g F',
            valueTint: p.chartOrange,
          ),
        if (items.length > 8) _note(p, '+${items.length - 8} more foods'),
        const SizedBox(height: 4),
        _note(
          p,
          '${items.length} FOOD${items.length == 1 ? '' : 'S'} · '
          '${calories.round()} KCAL IN THIS MEAL',
        ),
        const SizedBox(height: 10),
        if (onLogProposal != null)
          PrimaryButton(
            key: const ValueKey<String>('ai-log-proposal'),
            label: 'Log ${items.length} item${items.length == 1 ? '' : 's'}',
            icon: Icons.check_rounded,
            height: 46,
            fontSize: 10,
            onPressed: onLogProposal,
          )
        else
          _savedNote(p, 'READY FOR YOUR DIARY', tint),
      ],
    );
  }

  Widget _logged(AppColors p, Map<String, dynamic> data, Color tint) {
    final List<Map<String, dynamic>> items = jMapList(data['items']);
    final Map<String, dynamic> totals = jMap(data['today_totals']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items)
          _row(
            p,
            title: jStr(item['name']),
            value: '${_num(item['calories'])} kcal',
            detail: '${_num(item['protein'])} g protein',
            valueTint: p.chartOrange,
          ),
        if (totals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          _macroBar(
            p,
            now: _num(totals['calories']),
            protein: _num(totals['protein']),
          ),
        ],
        const SizedBox(height: 10),
        _savedNote(p, 'ADDED TO YOUR DIARY', tint),
      ],
    );
  }

  Widget _logs(AppColors p, Map<String, dynamic> data, Color tint) {
    final List<Map<String, dynamic>> items = jMapList(data['items']);
    final Map<String, dynamic> totals = jMap(data['totals']);
    if (items.isEmpty) return _note(p, 'Nothing logged on that day.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items.take(6))
          _row(
            p,
            title: jStr(item['name']),
            subtitle:
                '${_num(item['amount'])} ${jStr(item['amountType']).toUpperCase()}'
                .trim(),
            value: '${_num(item['calories'])} kcal',
            detail: '${_num(item['protein'])} g protein',
            valueTint: p.foreground,
          ),
        if (items.length > 6) _note(p, '+${items.length - 6} more entries'),
        const SizedBox(height: 8),
        _macroBar(
          p,
          now: _num(totals['calories']),
          protein: _num(totals['protein']),
        ),
      ],
    );
  }

  Widget _summary(AppColors p, Map<String, dynamic> data) {
    final Map<String, dynamic> totals = jMap(data['totals']);
    final Map<String, dynamic> targets = jMap(data['targets']);
    final Map<String, dynamic> left = jMap(data['left']);
    final double eaten = _n(totals['calories']);
    final double target = _n(targets['calories']);
    final double progress = target <= 0 ? 0 : (eaten / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(_num(left['calories']), style: T.number(28, p.foreground)),
            const SizedBox(width: 5),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                'KCAL LEFT',
                style: T.label(7.5, p.slateMuted, spacing: 1.2),
              ),
            ),
            const Spacer(),
            Text(
              '${_num(left['protein'])} g P LEFT',
              style: T.label(8, p.chartGreen, spacing: 1.1),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: p.hairline,
            valueColor: AlwaysStoppedAnimation<Color>(p.chartOrange),
          ),
        ),
        const SizedBox(height: 10),
        _macroBar(p, now: _num(totals['protein']), protein: ''),
        const SizedBox(height: 6),
        _note(
          p,
          '${_num(totals['calories'])} of ${_num(targets['calories'])} kcal · '
          '${_num(totals['protein'])} of ${_num(targets['protein'])} g protein',
        ),
      ],
    );
  }

  Widget _vaultList(
    AppColors p,
    List<Map<String, dynamic>> items,
    Color tint,
  ) {
    if (items.isEmpty) return _note(p, 'The Vault is empty.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items.take(5))
          _row(
            p,
            title: jStr(item['name']),
            subtitle:
                'PER ${_num(item['serving_grams'])} G'
                '${jStr(item['serving_unit']).isEmpty ? '' : ' · ${jStr(item['serving_unit']).toUpperCase()}'}',
            value: '${_num(item['calories'])} kcal',
            detail: '${_num(item['protein'])} g P · '
                '${_num(item['carbs'])} g C · ${_num(item['fats'])} g F',
            valueTint: tint,
          ),
        if (items.length > 5) _note(p, '+${items.length - 5} more foods'),
      ],
    );
  }

  Widget _recipeList(
    AppColors p,
    List<Map<String, dynamic>> items,
    Color tint,
  ) {
    if (items.isEmpty) return _note(p, 'The Flavor Vault is empty.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Map<String, dynamic> item in items.take(5))
          _row(
            p,
            title: jStr(item['name']),
            subtitle: '${jMapList(item['ingredients']).length} INGREDIENTS',
            value: '${_num(item['calories'])} kcal',
            detail: '${_num(item['protein'])} g protein per recipe',
            valueTint: tint,
          ),
        if (items.length > 5) _note(p, '+${items.length - 5} more recipes'),
      ],
    );
  }

  Widget _recipe(AppColors p, Map<String, dynamic> data, Color tint) {
    final List<Map<String, dynamic>> ingredients = jMapList(data['ingredients']);
    final String instructions = jStr(data['instructions']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _pill(p, '${_num(data['calories'])} KCAL', p.chartOrange),
            const SizedBox(width: 6),
            _pill(p, '${_num(data['protein'])} G PROTEIN', tint),
          ],
        ),
        const SizedBox(height: 12),
        for (final Map<String, dynamic> item in ingredients.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: <Widget>[
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_num(item['amount'])} ${jStr(item['amountType'])} '
                    '${jStr(item['name'])}',
                    style: T.body(11, p.slateSecondary, weight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${_num(item['calories'])} kcal',
                  style: T.label(8, p.slateMuted, spacing: 0.4),
                ),
              ],
            ),
          ),
        if (instructions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            instructions,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: T.body(11, p.slateSecondary, height: 1.45),
          ),
        ],
        if (data['saved'] == true) ...<Widget>[
          const SizedBox(height: 10),
          _savedNote(p, 'SAVED TO FLAVOR VAULT', tint),
        ],
      ],
    );
  }

  Widget _profile(AppColors p, Map<String, dynamic> data) {
    final List<(String, String)> stats = <(String, String)>[
      ('STREAK', '${_num(data['streak_days'])} days'),
      ('SESSIONS', '${_num(data['sessions_7d'])} / 7d'),
      ('SETS', _num(data['sets_7d'])),
      ('VOLUME', '${_num(data['volume_7d_kg'])} kg'),
      ('WEIGHT', '${_num(data['weight_kg'])} kg'),
      ('RECIPES', _num(data['recipes'])),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final (String, String) stat in stats)
              Container(
                width: 92,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: p.hairline,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      stat.$1,
                      style: T.label(6.8, p.slateMuted, spacing: 1.0),
                    ),
                    const SizedBox(height: 4),
                    Text(stat.$2, style: T.number(12, p.foreground)),
                  ],
                ),
              ),
          ],
        ),
        if (jStr(data['goal']).isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _note(
            p,
            'Goal ${jStr(data['goal'])} · ${_num(data['daily_targets'] is Map ? jMap(data['daily_targets'])['calories'] : null)} kcal target',
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Pieces
  // ---------------------------------------------------------------------------

  Widget _row(
    AppColors p, {
    required String title,
    required String value,
    String subtitle = '',
    String detail = '',
    Color? valueTint,
    String? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.title(11.5, p.foreground),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: T.label(6.8, p.slateMuted, spacing: 0.9),
                  ),
                ],
                if (detail.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: T.body(9.5, p.slateMuted, weight: FontWeight.w600),
                  ),
                ],
                if (trailing != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    trailing.toUpperCase(),
                    style: T.label(6.5, p.primary, spacing: 0.9),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: T.title(10.5, valueTint ?? p.foreground),
          ),
        ],
      ),
    );
  }

  Widget _macroBar(AppColors p, {required String now, required String protein}) {
    return Row(
      children: <Widget>[
        Icon(Icons.local_fire_department_rounded, size: 13, color: p.chartOrange),
        const SizedBox(width: 4),
        Text('$now kcal today', style: T.label(7.5, p.slateMuted, spacing: 0.3)),
        if (protein.isNotEmpty) ...<Widget>[
          const SizedBox(width: 10),
          Icon(Icons.bolt_rounded, size: 13, color: p.chartGreen),
          const SizedBox(width: 4),
          Text(
            '$protein g protein',
            style: T.label(7.5, p.slateMuted, spacing: 0.3),
          ),
        ],
      ],
    );
  }

  Widget _pill(AppColors p, String text, Color tint) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: T.label(6.8, tint, spacing: 0.8)),
    );
  }

  Widget _savedNote(AppColors p, String text, Color tint) {
    return Row(
      children: <Widget>[
        Icon(Icons.check_circle_rounded, size: 13, color: tint),
        const SizedBox(width: 5),
        Text(text, style: T.label(7, tint, spacing: 1.1)),
      ],
    );
  }

  Widget _note(AppColors p, String text) {
    return Text(
      text,
      style: T.label(7.5, p.slateMuted, spacing: 0.8).copyWith(height: 1.4),
    );
  }

  String _num(Object? value, [String fallback = '0']) {
    if (value is num) {
      if (value == value.roundToDouble()) return '${value.round()}';
      return value.toStringAsFixed(1);
    }
    if (value is String && value.isNotEmpty) return value;
    return fallback;
  }

  double _n(Object? value) => value is num ? value.toDouble() : 0;
}
