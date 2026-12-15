import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  runApp(
    ProviderScope(
      // Netzwerkfehler (z. B. offline am Wasser) nicht endlos wiederholen.
      retry: (count, error) => null,
      child: const KescherApp(),
    ),
  );
}
