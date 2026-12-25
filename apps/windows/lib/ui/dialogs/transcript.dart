import 'dart:async';
import 'dart:io';

import 'package:flux_core/flux_core.dart';

import '../../services/ollama_client.dart';
import '../../state/app.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/menu.dart';
import '../kit/theme.dart';

/// Lecture d'une transcription ou d'un résumé.
Future<void> openTranscript(BuildContext context, FluxApp app, LibraryItem item, {bool summary = false}) async {
  final path = summary ? item.summaryPath : item.transcriptPath;
  if (path == null) return;
  String text;
  try {
    text = await File(path).readAsString();
  } catch (_) {
    app.toasts.error('Le fichier texte est introuvable : il a été déplacé ou supprimé.');
    return;
  }
  if (!context.mounted) return;
  await showFluxDialog(
    context,
    width: 760,
    (dialog) => DialogBody(
      title: '${summary ? 'Résumé' : 'Transcription'} : ${item.title}',
      icon: summary ? LucideIcons.sparkles : LucideIcons.fileText,
      actions: [
        FluxButton('Ouvrir le dossier', icon: LucideIcons.folderOpen, onPressed: () => app.reveal(path)),
        FluxButton('Copier', icon: LucideIcons.copy, onPressed: () => app.copy(text, 'Texte copié.')),
        if (!summary && item.summaryPath != null)
          FluxButton('Voir le résumé', icon: LucideIcons.sparkles, onPressed: () {
            Navigator.of(dialog).pop();
            unawaited(openTranscript(context, app, item, summary: true));
          }),
      ],
      child: SelectionArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!summary) Padding(padding: const EdgeInsets.only(bottom: 16), child: SelectionContainer.disabled(child: _SummaryPanel(app, item))),
          ..._markdown(dialog, text),
        ]),
      ),
    ),
  );
}

List<Widget> _markdown(BuildContext context, String text) {
  Widget line(String raw) {
    if (raw.startsWith('#')) {
      final level = raw.indexOf(' ');
      return Padding(padding: const EdgeInsets.only(top: 8, bottom: 8), child: Text(raw.substring(level + 1), style: level <= 1 ? context.t.h3 : context.t.strong));
    }
    final quote = raw.startsWith('> '), bullet = RegExp(r'^\s*[-*] ').hasMatch(raw);
    final body = raw.replaceFirst(RegExp(r'^(> |\s*[-*] )'), '').trimRight();
    final spans = <TextSpan>[];
    body.splitMapJoin(RegExp(r'\*\*(.+?)\*\*'), onMatch: (m) {
      final stamp = m.group(1)!.startsWith('[');
      spans.add(TextSpan(text: m.group(1), style: TextStyle(fontWeight: FontWeight.w700, color: stamp ? context.c.primary : null)));
      return '';
    }, onNonMatch: (s) {
      spans.add(TextSpan(text: s));
      return '';
    });
    return Padding(
      padding: EdgeInsets.only(bottom: 9, left: bullet ? 8 : 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (bullet) Text('•  ', style: context.t.base),
        Expanded(child: Text.rich(TextSpan(children: spans), style: quote ? context.t.small.copyWith(fontStyle: FontStyle.italic) : context.t.base.copyWith(height: 1.65))),
      ]),
    );
  }

  return [for (final l in text.split('\n')) if (l.trim().isNotEmpty) line(l)];
}

/// Détection explicite d'Ollama sur cet ordinateur, puis choix du modèle.
class _SummaryPanel extends StatefulWidget {
  const _SummaryPanel(this.app, this.item);
  final FluxApp app;
  final LibraryItem item;
  @override
  State<_SummaryPanel> createState() => _SummaryPanelState();
}

class _SummaryPanelState extends State<_SummaryPanel> {
  OllamaStatus? _status;
  bool _busy = false;
  String _model = '';

  Future<void> _detect() async {
    setState(() => _busy = true);
    final s = await widget.app.ollama.status();
    if (!mounted) return;
    final saved = widget.app.settings.value.ollamaModel;
    setState(() {
      _busy = false;
      _status = s;
      _model = s.models.any((m) => m.name == saved) ? saved : s.models.firstOrNull?.name ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _status, app = widget.app;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(12)),
      child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: [
        if (s != null && s.models.isNotEmpty) ...[
          Select<String>(label: 'Modèle Ollama', width: 260, value: _model, options: [for (final m in s.models) (m.name, [m.name, ?m.parameterSize].join(' · '))], onChanged: (v) => setState(() => _model = v)),
          FluxButton.primary('Résumer', icon: LucideIcons.sparkles, onPressed: () => app.guard(() async {
                await app.settings.patch({'ollamaModel': _model});
                app.queue.summarize(widget.item, _model);
                if (context.mounted) Navigator.of(context).pop();
                app.toasts.show('Résumé lancé.', action: 'Voir', onAction: () => app.go(AppPage.downloads));
              })),
        ] else ...[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              s == null
                  ? 'Résumé sur cet ordinateur avec Ollama, un logiciel gratuit à installer à part. Rien n’est envoyé sur Internet.'
                  : s.available
                      ? 'Ollama est lancé, mais aucun modèle n’est installé. Dans un terminal : ollama pull mistral'
                      : 'Ollama n’est pas détecté. Installez-le depuis ollama.com/download, téléchargez un modèle avec « ollama pull mistral », puis réessayez.',
              style: context.t.small,
            ),
          ),
          FluxButton('Détecter Ollama', small: true, busy: _busy, onPressed: _detect),
        ],
      ]),
    );
  }
}
