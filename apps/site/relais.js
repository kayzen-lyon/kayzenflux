/* Relais des téléchargements de KAYZEN Flux : /telechargements/* et /updates/*.
   - Windows à partir de la 2.0 et latest.yml : version GitHub WINDOWS_RELEASE ;
   - Android à partir de la 1.0.1 : version GitHub android-vANDROID_RELEASE ;
   - macOS et Linux à partir de la 2.0, macos.yml : version GitHub mac-linux-vMAC_LINUX_RELEASE ;
   - latest-linux.yml reste celui de la 1.0 tant que la 2.0 n'a pas été essayée sur plusieurs distributions
     (l'ajouter à MAC_LINUX_FILES proposera la mise à jour aux AppImage 1.0) ;
   - extension, versions 1.0 et latest-mac.yml (une 1.0 pour Mac ne peut pas s'installer seule la 2.0) : espace web IONOS,
     joignable seulement en HTTP.
   Le reste du site est servi par les fichiers statiques.
   Revenir à la 1.0 pour les mises à jour : mettre WINDOWS_RELEASE à null et republier. */
export const ORIGIN = "http://telechargements.kayzen-lyon.com/";
export const WINDOWS_RELEASE = "2.0.1";
export const ANDROID_RELEASE = "1.0.1";
export const MAC_LINUX_RELEASE = "2.0.1";
const GITHUB = "https://github.com/kayzen-lyon/kayzenflux/releases/download/";

const MAC_LINUX_FILES = new Set([
  "macos.yml",
  ...["mac-arm64.dmg", "mac-x64.dmg", "linux-x86_64.AppImage", "linux-amd64.deb"].map((end) => `kayzen-flux-${MAC_LINUX_RELEASE}-${end}`),
]);

/** Adresse réelle d'un fichier demandé. */
export function source(name, release = WINDOWS_RELEASE) {
  if (release && (name === "latest.yml" || name === `kayzen-flux-${release}-win-x64.exe`)) {
    return `${GITHUB}v${release}/${name}`;
  }
  if (name === `kayzen-flux-${ANDROID_RELEASE}-android.apk`) return `${GITHUB}android-v${ANDROID_RELEASE}/${name}`;
  if (MAC_LINUX_FILES.has(name)) return `${GITHUB}mac-linux-v${MAC_LINUX_RELEASE}/${name}`;
  return ORIGIN + name;
}
