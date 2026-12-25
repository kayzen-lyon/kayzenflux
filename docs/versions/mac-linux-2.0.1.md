La nouvelle application KAYZEN Flux arrive sur macOS et Linux, avec les mêmes fonctions que sous Windows. Gratuite, sans publicité et sans compte.

**Quel fichier choisir ?**

- Mac avec puce Apple (M1 et suivants) : `kayzen-flux-2.0.1-mac-arm64.dmg`
- Mac Intel : `kayzen-flux-2.0.1-mac-x64.dmg` (macOS 12 ou plus récent)
- Debian 12, Ubuntu 22.04 ou plus récents : `kayzen-flux-2.0.1-linux-amd64.deb`
- Autres distributions Linux récentes (64 bits) : `kayzen-flux-2.0.1-linux-x86_64.AppImage`

**Mac, premier lancement :** glissez l'application dans Applications et ouvrez-la. Elle n'est pas signée auprès d'Apple, macOS la bloque donc une fois : ouvrez Réglages Système > Confidentialité et sécurité, puis cliquez sur « Ouvrir quand même ».

**Linux :** l'AppImage doit être rendue exécutable (clic droit > Propriétés). Le paquet `.deb` remplace la version 1.0.

Bibliothèque, réglages et abonnements de la version 1.0 sont repris. Les empreintes sont dans `SHA256SUMS.txt`.

## Nouveau par rapport à la 1.0

- Pause et reprise, même après un redémarrage.
- Extrait précis, avec un début et une fin.
- Conversion de vos propres fichiers, format prêt pour le montage.
- Éditeur d'étiquettes et de pochettes.
- Enregistrement de directs, limite de débit et horaires.
- Recherche des vidéos et des sons publics dans une page web.
- Page des nouveautés de vos abonnements, import depuis d'autres applications.
- Interface refaite, lecteur intégré, onglet « À propos ».

## À savoir

- Première version de cette application sur Mac et Linux : elle n'a pas encore été essayée sur toutes les machines. Si elle ne s'ouvre pas, écrivez à contact@kayzen-lyon.fr et gardez la [version 1.0](https://github.com/kayzen-lyon/kayzenflux/releases/tag/v1.0.0).

- Les médias payants, réservés aux abonnés ou protégés (DRM) sont signalés et jamais téléchargés.
- Mac et paquet `.deb` : l'application prévient d'une nouvelle version, à télécharger sur le site. L'AppImage se met à jour seule.
- FFmpeg (GPL) est fourni comme programme séparé et non modifié. Sous Linux, mpv et ses bibliothèques viennent d'Ubuntu 22.04 : licences et versions des sources dans le dossier `resources/licences-lib`. Toutes les licences sont dans l'application (À propos > Licences).
