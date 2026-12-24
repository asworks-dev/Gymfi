// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/key_vault.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppState state = await AppState.bootstrap(
    vault: const SecureKeyVault(),
  );
  runApp(GymFiApp(state: state));
}
