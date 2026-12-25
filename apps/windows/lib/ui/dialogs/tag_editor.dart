import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flux_core/flux_core.dart';
import 'package:path/path.dart' as p;

import '../../services/tag_service.dart';
import '../../state/app.dart';
import '../format.dart';
import '../kit/controls.dart';
import '../kit/dialog.dart';
import '../kit/field.dart';
import '../kit/theme.dart';

/// Éditeur d'étiquettes, pour un fichier ou plusieurs à la fois.
Future<void> editTags(BuildContext context, FluxApp app, List<String> paths) => showFluxDialog(context, width: 720, (_) => _TagEditor(app, paths));

class _TagEditor extends StatefulWidget {
  const _TagEditor(this.app, this.paths);
  final FluxApp app;
  final List<String> paths;
  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  final _fields = {for (final f in TagField.values) f: TextEditingController()};
  final _touched = <TagField>{};
  List<TagFile> _files = const [];
  final _failed = <String>[];
  CoverChange _cover = const KeepCover();
  bool _loading = true, _saving = false;
  int _done = 0;

  bool get _many => widget.paths.length > 1;

  /// À plusieurs, le titre et le numéro de piste restent propres à chaque fichier.
  List<TagField> get _shown => [for (final f in TagField.values) if (!_many || (f != TagField.title && f != TagField.track)) f];

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _read() async {
    final read = <TagFile>[];
    for (final path in widget.paths) {
      try {
        read.add(await widget.app.tags.read(path));
      } catch (_) {
        _failed.add(p.basename(path));
      }
      if (!mounted) return;
    }
    for (final f in _shown) {
      final values = {for (final t in read) t.tags[f] ?? ''};
      _fields[f]!.text = values.length == 1 ? values.first : '';
    }
    setState(() {
      _files = read;
      _loading = false;
    });
  }

  Map<TagField, String> get _changes => {for (final f in _shown) if (_touched.contains(f)) f: _fields[f]!.text.trim()};
  String? get _error => [for (final e in _changes.entries) ?checkTag(e.key, e.value)].firstOrNull;
  bool get _dirty => _cover is! KeepCover || _files.any((f) => _changes.entries.any((e) => (f.tags[e.key] ?? '') != e.value));

  Future<void> _pickCover() async {
    final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Images', extensions: ['jpg', 'jpeg', 'png'])]);
    if (file != null && mounted) setState(() => _cover = SetCover(file.path));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _done = 0;
    });
    final app = widget.app, changes = _changes;
    final errors = <String>[];
    for (final f in _files) {
      try {
        await app.player.release(f.path);
        await app.tags.write(f, {for (final e in changes.entries) if ((f.tags[e.key] ?? '') != e.value) e.key: e.value}, cover: _cover);
        final item = app.library.items.value.where((i) => i.filePath.toLowerCase() == f.path.toLowerCase()).firstOrNull;
        if (item != null) {
          final title = changes[TagField.title], artist = changes[TagField.artist];
          final size = await File(f.path).length();
          await app.library.update(item.id, (i) => i.copyWith(title: (title ?? '').isEmpty ? null : title, author: (artist ?? '').isEmpty ? null : artist, sizeBytes: size));
        }
      } on FluxException catch (e) {
        errors.add('${p.basename(f.path)} : ${e.message}');
      } catch (e) {
        app.log(e);
        errors.add('${p.basename(f.path)} : écriture impossible.');
      }
      if (!mounted) return;
      setState(() => _done++);
    }
    Navigator.of(context).pop();
    if (errors.isEmpty) {
      app.toasts.success(_many ? 'Étiquettes enregistrées dans ${_files.length} fichiers.' : 'Étiquettes enregistrées.');
    } else {
      app.toasts.error(errors.length == 1 ? errors.single : '${errors.length} fichiers n’ont pas pu être modifiés. ${errors.first}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, error = _error;
    // Fermer pendant l'écriture laisserait un lot à moitié modifié.
    return PopScope(
      canPop: !_saving,
      child: DialogBody(
      title: _many ? 'Étiquettes de ${widget.paths.length} fichiers' : 'Étiquettes',
      icon: LucideIcons.tags,
      actions: [
        FluxButton('Annuler', onPressed: _saving ? null : () => Navigator.of(context).pop()),
        FluxButton.primary(_saving ? 'Écriture $_done/${_files.length}' : 'Enregistrer', busy: _saving, onPressed: _loading || !_dirty || error != null || _files.isEmpty ? null : _save),
      ],
      child: _loading
          ? const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: Spinner(size: 26)))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_many ? 'Seuls les champs que vous modifiez sont écrits. Le son n’est pas réencodé.' : '${p.basename(widget.paths.single)} · le son n’est pas réencodé.', style: context.t.small),
              if (_failed.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Notice('Non pris en charge ou illisible : ${_failed.join(', ')}', danger: true, icon: LucideIcons.triangleAlert)),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, box) {
                  final row = box.maxWidth > 560;
                  final cover = _coverBox();
                  final fields = Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final f in _shown)
                      SizedBox(
                        width: f == TagField.title || f == TagField.comment || !row ? double.infinity : ((box.maxWidth - 176 - 24) - 13) / 2,
                        child: FluxField(
                          controller: _fields[f]!,
                          label: f.label,
                          placeholder: _many && {for (final t in _files) t.tags[f] ?? ''}.length > 1 ? 'Valeurs différentes' : null,
                          onChanged: (_) => setState(() => _touched.add(f)),
                          error: _touched.contains(f) ? checkTag(f, _fields[f]!.text) : null,
                        ),
                      ),
                  ]);
                  return row
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [cover, const SizedBox(width: 24), Expanded(child: fields)])
                      : Column(children: [cover, const SizedBox(height: 16), fields]);
                },
              ),
              if (_dirty) ...[
                const SizedBox(height: 20),
                Text('Aperçu avant et après', style: context.t.label),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 190),
                  decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(12)),
                  child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
                    for (final f in _files) ...[
                      if (_many) Text(p.basename(f.path), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.label),
                      for (final e in _changes.entries)
                        if ((f.tags[e.key] ?? '') != e.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(text: '${e.key.label} : '),
                                TextSpan(text: (f.tags[e.key] ?? '').isEmpty ? '(vide)' : f.tags[e.key], style: const TextStyle(decoration: TextDecoration.lineThrough)),
                                const TextSpan(text: '  →  '),
                                TextSpan(text: e.value.isEmpty ? '(vide)' : e.value, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                              ]),
                              style: context.t.small,
                            ),
                          ),
                      if (_cover is! KeepCover) Text(_cover is RemoveCover ? 'Pochette : retirée' : 'Pochette : remplacée', style: context.t.small),
                      if (_many) const SizedBox(height: 8),
                    ],
                  ]),
                ),
              ],
            ]),
      ),
    );
  }

  Widget _coverBox() {
    final c = context.c;
    final bytesOf = _files.map((f) => f.cover).nonNulls.firstOrNull;
    final image = switch (_cover) {
      KeepCover() => bytesOf == null ? null : Image.memory(bytesOf, fit: BoxFit.cover, cacheWidth: 360),
      RemoveCover() => null,
      SetCover(:final path) => Image.file(File(path), fit: BoxFit.cover, cacheWidth: 360),
    };
    return SizedBox(
      width: 176,
      child: Column(children: [
        Container(
          width: 176,
          height: 176,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
          child: image ?? Icon(LucideIcons.image, size: 34, color: c.body.withValues(alpha: 0.6)),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          FluxButton('Changer', small: true, onPressed: _pickCover),
          const SizedBox(width: 6),
          FluxIconButton(LucideIcons.trash2, tooltip: 'Retirer la pochette', size: 16, box: 34, danger: true, onPressed: image == null ? null : () => setState(() => _cover = const RemoveCover())),
        ]),
        if (_files.length == 1 && _files.first.probe.durationSec != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${clock(_files.first.probe.durationSec!)} · ${bytes(File(_files.first.path).lengthSync())}', style: context.t.meta)),
      ]),
    );
  }
}
