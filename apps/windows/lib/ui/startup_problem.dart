import 'kit/controls.dart';
import 'kit/theme.dart';

/// Écran affiché quand les données ne peuvent pas être lues au démarrage.
class StartupProblem extends StatelessWidget {
  const StartupProblem({super.key, required this.folder, required this.onRetry, required this.onQuit});
  final String folder;
  final VoidCallback onRetry, onQuit;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'KAYZEN Flux',
        debugShowCheckedModeBanner: false,
        theme: fluxTheme(Brightness.light),
        darkTheme: fluxTheme(Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.c.bg,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(LucideIcons.folderLock, size: 46, color: context.c.primary),
                    const SizedBox(height: 18),
                    Text('Vos données ne sont pas lisibles pour le moment', textAlign: TextAlign.center, style: context.t.h2),
                    const SizedBox(height: 10),
                    Text(
                      'Un autre programme (antivirus, sauvegarde) retient peut-être un fichier de KAYZEN Flux. Rien n’a été modifié ni effacé. Attendez un instant, puis réessayez.',
                      textAlign: TextAlign.center,
                      style: context.t.base.copyWith(color: context.c.body),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(folder, textAlign: TextAlign.center, style: context.t.small),
                    const SizedBox(height: 24),
                    Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                      FluxButton('Quitter', onPressed: onQuit),
                      FluxButton.primary('Réessayer', icon: LucideIcons.rotateCw, autofocus: true, onPressed: onRetry),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
