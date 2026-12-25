import 'package:flux_core/flux_core.dart';
import 'package:test/test.dart';

void main() {
  test('le nom du site remplace « Generic » par l’hôte', () {
    expect(siteName('Generic', 'https://www.exemple.fr/v.mp4'), 'exemple.fr');
    expect(siteName('', 'https://media.exemple.fr/v.mp4'), 'media.exemple.fr');
    expect(siteName('Vimeo', 'https://vimeo.com/1'), 'Vimeo');
    expect(siteName('Generic', null), '');
  });
}
