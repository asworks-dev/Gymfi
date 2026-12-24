// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../app.dart';
import '../models/food_entry.dart';
import '../models/food_result.dart';
import '../screens/ai_chat_screen.dart';
import '../services/barcode_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import 'custom_db_sheet.dart';

enum _BarcodeFallback { close, custom, ai }

class ScannerSheet extends StatefulWidget {
  const ScannerSheet({super.key, this.barcodes});

  /// Injectable for tests; production uses the real database lookup.
  final BarcodeService? barcodes;

  @override
  State<ScannerSheet> createState() => _ScannerSheetState();
}

class _ScannerSheetState extends State<ScannerSheet>
    with WidgetsBindingObserver {
  late final BarcodeService _barcodes = widget.barcodes ?? BarcodeService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _manual = TextEditingController();
  final TextEditingController _amount = TextEditingController(text: '100');

  MobileScannerController? _controller;
  bool _cameraOpen = false;
  bool _searching = false;
  String _status = 'Checking Open Food Facts…';
  String? _error;
  FoodResult? _selected;
  String _amountType = 'grams';
  bool _showNutrition = false;

  bool get _cameraSupported {
    if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS)) {
      return true;
    }
    return kIsWeb;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_cameraSupported) {
      _controller = MobileScannerController(
        formats: const <BarcodeFormat>[
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
        ],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_cameraOpen || _searching || _selected != null) return;
    // The user may have changed the permission in the system settings while
    // the app was away. Start again without closing the sheet.
    _retryCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _manual.dispose();
    _amount.dispose();
    _controller?.dispose();
    super.dispose();
  }

  /// Show the preview first, then let [MobileScanner] start the controller
  /// when it is mounted. Calling `start()` from `initState` is too early: the
  /// controller has no platform view yet, so Android reported the camera as
  /// unavailable even with permission granted.
  void _openCamera() {
    if (_controller == null) return;
    setState(() {
      _cameraOpen = true;
      _error = null;
      _showNutrition = false;
    });
  }

  Future<void> _retryCamera() async {
    final MobileScannerController? controller = _controller;
    if (controller == null) return;
    try {
      await controller.start();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  Future<void> _openSettings() async {
    if (kIsWeb) return;
    await openAppSettings();
  }

  Future<void> _closeCamera() async {
    try {
      await _controller?.stop();
    } catch (_) {
      // Camera was never started.
    }
    if (!mounted) return;
    setState(() {
      _cameraOpen = false;
      _showNutrition = false;
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_searching || _selected != null) return;
    for (final Barcode barcode in capture.barcodes) {
      final String? value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        _closeCamera();
        _lookup(value);
        return;
      }
    }
  }

  int _lookupId = 0;

  Future<void> _lookup(String code) async {
    final String trimmed = code.trim();
    if (trimmed.isEmpty) return;
    final int request = ++_lookupId;
    final AppColors p = context.palette;
    setState(() {
      _searching = true;
      _status = 'Checking Open Food Facts…';
      _error = null;
      _selected = null;
      _showNutrition = false;
    });
    final BarcodeLookup? lookup = await _barcodes.lookup(
      trimmed,
      onProgress: (String label) {
        if (mounted && request == _lookupId) {
          setState(() => _status = label);
        }
      },
    );
    final FoodResult? result = lookup?.food;
    if (!mounted || request != _lookupId) return;

    if (result == null) {
      setState(() => _searching = false);
      final _BarcodeFallback? fallback = await showDialog<_BarcodeFallback>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          backgroundColor: p.sheet,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: Text('PRODUCT NOT FOUND', style: T.title(17, p.foreground)),
          content: Text(
            'We could not find barcode $trimmed in the food databases. You can '
            'create it yourself, or ask GymFi AI to look it up on the web.',
            style: T.body(12, p.slateSecondary),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_BarcodeFallback.close),
              child: Text(
                'CLOSE',
                style: T.label(9, p.slateMuted, spacing: 1.2),
              ),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_BarcodeFallback.custom),
              child: Text(
                'CREATE CUSTOM',
                style: T.label(9, p.primary, spacing: 1.2),
              ),
            ),
            TextButton(
              key: const ValueKey<String>('barcode-ask-ai'),
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_BarcodeFallback.ai),
              child: Text(
                'ASK AI',
                style: T.label(9, p.primary, spacing: 1.2),
              ),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (fallback == _BarcodeFallback.custom) {
        Navigator.of(context).pop();
        showAppSheet<void>(
          context: context,
          builder: (BuildContext _) => const CustomDbSheet(),
        );
      } else if (fallback == _BarcodeFallback.ai) {
        final NavigatorState navigator = Navigator.of(context);
        navigator.pop();
        navigator.push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (BuildContext _) => AiChatScreen(
              initialMessage:
                  'Barcode $trimmed could not be found in Open Food Facts, USDA '
                  'or Spoonacular. Please look it up on the web and tell me the '
                  'product name and nutrition for one serving. If you cannot '
                  'find it, ask me to read the label. Do not log it yet.',
            ),
          ),
        );
      }
      return;
    }

    final FoodMeasure? serving = result.measures.length > 1 ? result.measures[1] : null;
    setState(() {
      _selected = result;
      _searching = false;
      _amountType = serving?.label ?? '100g';
      _amount.text = serving == null ? '100' : '1';
    });
  }

  /// Reads a barcode from a photo with the same on-device engine the original
  /// app used (ML Kit on Android, Apple Vision on iOS/macOS). No AI key is
  /// required and no image leaves the device.
  Future<void> _scanImage() async {
    final MobileScannerController? controller = _controller;
    if (controller == null || kIsWeb) {
      setState(() {
        _error = 'Photo scanning is available in the mobile app. Use the live camera or type the code.';
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 90,
      );
      if (file == null) {
        if (mounted) setState(() => _searching = false);
        return;
      }
      if (_cameraOpen) await _closeCamera();
      final BarcodeCapture? capture = await controller.analyzeImage(file.path);
      final String? code = _firstBarcode(capture);
      if (!mounted) return;
      if (code == null) {
        setState(() {
          _searching = false;
          _error = 'Could not detect a barcode in that photo. Try again or type the code.';
        });
        return;
      }
      await _lookup(code);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = 'Could not read that photo. Try the live camera or type the code.';
      });
    }
  }

  String? _firstBarcode(BarcodeCapture? capture) {
    for (final Barcode barcode in capture?.barcodes ?? const <Barcode>[]) {
      final String? value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  void _add() {
    final FoodResult? food = _selected;
    if (food == null) return;
    final double? parsed = double.tryParse(
      _amount.text.trim().replaceAll(',', '.'),
    );
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      showToast(context, 'Enter an amount above zero');
      return;
    }
    if (_amountType != 'grams' && food.measureFor(_amountType) == null) {
      showToast(context, 'Pick a portion again');
      return;
    }
    final double quantity = parsed;
    final FoodMeasure? measure = food.measureFor(_amountType);
    final double grams = measure != null ? quantity * measure.gramWeight : quantity;
    if (!grams.isFinite || grams <= 0) {
      showToast(context, 'Enter an amount above zero');
      return;
    }
    final double ratio = grams / 100;
    AppScope.read(context).addLog(
      FoodDraft(
        name: food.name,
        amount: quantity,
        amountType: _amountType,
        calories: food.caloriesPer100g * ratio,
        protein: food.proteinPer100g * ratio,
        carbs: food.carbsPer100g * ratio,
        fats: food.fatsPer100g * ratio,
        sodium: food.sodiumPer100g * ratio,
      ),
    );
    Navigator.of(context).pop();
  }

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    final AppColors p = context.palette;
    final bool denied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      key: const ValueKey<String>('scanner-camera-error'),
      color: p.field,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            denied ? Icons.no_photography_rounded : Icons.camera_alt_rounded,
            size: 28,
            color: p.slateMuted,
          ),
          const SizedBox(height: 10),
          Text(
            denied ? 'CAMERA ACCESS IS OFF' : 'CAMERA COULD NOT START',
            textAlign: TextAlign.center,
            style: T.label(9, p.foreground, spacing: 1.3),
          ),
          const SizedBox(height: 4),
          Text(
            denied
                ? 'Allow Camera for GymFi in Settings, then tap Retry.'
                : 'Tap Retry. If it still fails, type the code or scan a photo.',
            textAlign: TextAlign.center,
            style: T.label(7.5, p.slateMuted, spacing: 0.8),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (denied && !kIsWeb) ...<Widget>[
                TextButton(
                  key: const ValueKey<String>('scanner-open-settings'),
                  onPressed: _openSettings,
                  child: Text(
                    'SETTINGS',
                    style: T.label(8.5, p.primary, spacing: 1.1),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              TextButton(
                key: const ValueKey<String>('scanner-retry-camera'),
                onPressed: _retryCamera,
                child: Text(
                  'RETRY',
                  style: T.label(8.5, p.primary, spacing: 1.1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: 'Scanner',
      subtitle: 'Scan a barcode or type the code',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_cameraOpen && _selected == null && !_searching)
            Column(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: SizedBox(
                    height: 240,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        MobileScanner(
                          controller: _controller,
                          onDetect: _onDetect,
                          errorBuilder: _cameraError,
                        ),
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 230,
                              height: 140,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: p.primary.withValues(alpha: 0.9),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GlassButton(
                        label: 'Stop camera',
                        icon: Icons.close_rounded,
                        height: 46,
                        onPressed: _closeCamera,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton(
                        label: 'Type code',
                        icon: Icons.keyboard_rounded,
                        height: 46,
                        onPressed: _closeCamera,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            )
          else if (_cameraSupported && _selected == null && !_searching) ...<Widget>[
            Container(
              height: 168,
              decoration: BoxDecoration(
                color: p.isDark ? p.field : p.subCard,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.hairline),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 42,
                    color: p.slateMuted.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'CAMERA OFFLINE',
                    style: T.label(9, p.slateMuted, spacing: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'START CAMERA OR SCAN A PHOTO BELOW',
                    style: T.label(7.5, p.slateMuted, spacing: 1.2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: GlassButton(
                    label: 'Start camera',
                    icon: Icons.camera_alt_rounded,
                    height: 48,
                    onPressed: _openCamera,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GlassButton(
                    label: 'Scan photo',
                    icon: Icons.image_rounded,
                    height: 48,
                    onPressed: _searching ? null : _scanImage,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          if (_searching)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: <Widget>[
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.6, color: p.primary),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _status.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: T.label(9, p.slateMuted, spacing: 1.5),
                  ),
                ],
              ),
            )
          else if (_selected != null)
            _buildResult(p)
          else ...<Widget>[
            if (_error != null) ...<Widget>[
              Text(
                _error!.toUpperCase(),
                textAlign: TextAlign.center,
                style: T.label(8.5, p.danger, spacing: 0.8),
              ),
              const SizedBox(height: 14),
            ],
            const FieldLabel('Barcode'),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppField(
                    controller: _manual,
                    hint: 'Enter barcode...',
                    keyboardType: TextInputType.number,
                    onSubmitted: _lookup,
                  ),
                ),
                const SizedBox(width: 10),
                RoundIconButton(
                  icon: Icons.check_rounded,
                  onTap: () => _lookup(_manual.text),
                  size: 50,
                  radius: 16,
                  background: p.primary,
                  color: p.onPrimary,
                  border: false,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: GlassButton(
                    label: 'Create custom',
                    icon: Icons.add_rounded,
                    height: 48,
                    onPressed: () => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) => const CustomDbSheet(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResult(AppColors p) {
    final FoodResult food = _selected!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey<String>('scanner-result-row'),
            borderRadius: BorderRadius.circular(22),
            onTap: () => setState(() => _showNutrition = !_showNutrition),
            child: Ink(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(
                color: p.isDark ? p.subCard : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          food.name.toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.title(14, p.foreground),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${food.caloriesPer100g.round()} KCAL · '
                          '${food.proteinPer100g.round()} G PROTEIN',
                          style: T.label(9, p.slateMuted, spacing: 1),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'PER 100 G · ${food.sourceLabel.toUpperCase()}',
                          style: T.label(7, p.slateMuted, spacing: 1),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showNutrition
                        ? Icons.expand_less_rounded
                        : Icons.chevron_right_rounded,
                    size: 20,
                    color: p.slateMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showNutrition) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.subCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                _NutritionCell(
                  label: 'CARBS',
                  value: '${food.carbsPer100g.round()} g',
                ),
                _NutritionCell(
                  label: 'FATS',
                  value: '${food.fatsPer100g.round()} g',
                ),
                _NutritionCell(
                  label: 'SODIUM',
                  value: '${food.sodiumPer100g.round()} mg',
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const FieldLabel('Quantity'),
                  const SizedBox(height: 6),
                  AppField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    fontSize: 20,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const FieldLabel('Unit'),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: p.field,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: p.isDark ? Colors.transparent : Colors.white.withValues(alpha: 0.45),
                        width: 2,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _amountType,
                        isExpanded: true,
                        dropdownColor: p.sheet,
                        icon: Icon(Icons.expand_more_rounded, size: 18, color: p.slateMuted),
                        style: T.label(10, p.foreground, spacing: 0.8),
                        items: <DropdownMenuItem<String>>[
                          for (final FoodMeasure measure in food.measures)
                            DropdownMenuItem<String>(
                              value: measure.label,
                              child: Text(measure.label.toUpperCase()),
                            ),
                          const DropdownMenuItem<String>(
                            value: 'grams',
                            child: Text('GRAMS'),
                          ),
                        ],
                        onChanged: (String? value) {
                          if (value != null) setState(() => _amountType = value);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: <Widget>[
            Expanded(
              child: GlassButton(
                label: 'Back',
                height: 56,
                onPressed: () => setState(() => _selected = null),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: 'Add Food',
                height: 56,
                fontSize: 11,
                onPressed: _add,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NutritionCell extends StatelessWidget {
  const _NutritionCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: T.number(15, p.foreground)),
          const SizedBox(height: 2),
          Text(label, style: T.label(6.8, p.slateMuted, spacing: 0.9)),
        ],
      ),
    );
  }
}
