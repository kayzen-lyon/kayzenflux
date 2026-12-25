import 'package:flutter_test/flutter_test.dart';
import 'package:kayzen_flux/services/appimage.dart';
import 'package:kayzen_flux/services/native/posix.dart' show descendants;

void main() {
  test('descendance d’un programme : enfants avant parents, le reste est ignoré', () {
    expect(descendants(10, {10: 1, 11: 10, 12: 11, 13: 10, 99: 1}), [12, 11, 13, 10]);
    expect(descendants(10, const {}), [10]);
  });

  test('fiche de menu : chemin protégé', () {
    expect(desktopEntry('/home/a/Mes jeux/K 100%.AppImage'), contains('Exec="/home/a/Mes jeux/K 100%%.AppImage" %u\n'));
    // La norme demande deux barres : une pour la valeur, une pour la commande.
    expect(desktopEntry(r'/tmp/a$b'), contains(r'Exec="/tmp/a\\$b" %u'));
    expect(desktopEntry('/x'), contains('MimeType=x-scheme-handler/kayzenflux;'));
  });
}
