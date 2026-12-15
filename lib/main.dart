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
