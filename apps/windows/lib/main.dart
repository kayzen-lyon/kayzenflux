import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flux_core/flux_core.dart';

import 'services/paths.dart';
import 'services/shell.dart';
import 'state/app.dart';
import 'ui/frame.dart';
import 'ui/kit/theme.dart';
import 'ui/startup_problem.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final shell = WindowsShell();
  await shell.start();
  final app = FluxApp(shell, AppPaths.detect(version: appVersion, downloadsFolder: shell.downloads));
  final standard = FlutterError.onError;
  FlutterError.onError = (d) {
    app.log(d.exceptionAsString());
    if (kDebugMode) standard?.call(d);
  };
  PlatformDispatcher.instance.onError = (e, _) {
    app.log(e);
    return true;
  };
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Outfit'], await rootBundle.loadString('assets/licenses/Outfit-OFL.txt'));
    yield LicenseEntryWithLineBreaks(const ['Plus Jakarta Sans'], await rootBundle.loadString('assets/licenses/PlusJakartaSans-OFL.txt'));
  });
  await _loadOrExplain(app);
  await shell.setPlacement(app.settings.value.window);
  runApp(ProviderScope(overrides: [appProvider.overrideWithValue(app)], child: const FluxRoot()));
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(app.start(args)));
}

/// Lit les données. Si Windows refuse (fichier retenu, disque débranché), l'application l'explique
/// et propose de réessayer : elle ne doit ni rester invisible, ni repartir d'une liste vide.
Future<void> _loadOrExplain(FluxApp app) async {
  while (true) {
    try {
      return await app.load();
    } catch (e) {
      app.log(e);
      final again = Completer<void>();
      app.shell.onCloseRequested = () => unawaited(app.shell.quit());
      await app.shell.setPlacement(null);
      runApp(StartupProblem(folder: app.paths.dataDir, onRetry: () => again.isCompleted ? null : again.complete(), onQuit: app.shell.quit));
      await again.future;
    }
  }
}

class FluxRoot extends ConsumerWidget {
  const FluxRoot({super.key});
  static final _light = fluxTheme(Brightness.light), _dark = fluxTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(settingsProvider.select((s) => s.theme)), app = ref.read(appProvider);
    return MaterialApp(
      title: 'KAYZEN Flux',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: switch (theme) { AppThemeMode.light => ThemeMode.light, AppThemeMode.dark => ThemeMode.dark, AppThemeMode.system => ThemeMode.system },
      themeAnimationDuration: app.shell.animations ? Motion.slow : Duration.zero,
      themeAnimationCurve: Motion.curve,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: !app.shell.animations || MediaQuery.disableAnimationsOf(context)), child: child!),
      home: const AppFrame(),
    );
  }
}
