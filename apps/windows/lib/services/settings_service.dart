import 'package:flutter/foundation.dart';
import 'package:flux_core/flux_core.dart';

import 'json_files.dart';

final class SettingsService {
  SettingsService(this._files, String downloadDir) : state = ValueNotifier(Settings.defaults(downloadDir: downloadDir));

  final JsonFiles _files;
  final ValueNotifier<Settings> state;
  Settings get value => state.value;

  Future<void> load() async {
    state.value = Settings.fromFiles(await _files.read('settings.json'), await _files.read('settings-v2.json'), downloadDir: state.value.downloadDir);
  }

  Future<void> patch(Map<String, Object?> changes) async {
    state.value = state.value.patch(changes);
    await Future.wait([_files.write('settings.json', state.value.toV1Json()), _files.write('settings-v2.json', state.value.toV2Json())]);
  }
}
