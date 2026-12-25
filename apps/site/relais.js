/* Relais des téléchargements de KAYZEN Flux : /telechargements/* et /updates/*.
   - Windows à partir de la 2.0 et latest.yml : version GitHub WINDOWS_RELEASE ;
   - Android à partir de la 1.0.1 : version GitHub android-vANDROID_RELEASE ;
   - macOS, Linux, extension et Windows 1.0 : espace web IONOS,
     joignable seulement en HTTP.
   Le reste du site est servi par les fichiers statiques.
   Revenir à la 1.0 pour les mises à jour : mettre WINDOWS_RELEASE à null et republier. */
export const ORIGIN = "http://telechargements.kayzen-lyon.com/";
export const WINDOWS_RELEASE = "2.0.1";
export const ANDROID_RELEASE = "1.0.1";
const GITHUB = "https://github.com/kayzen-lyon/kayzenflux/releases/download/";

/** Adresse réelle d'un fichier demandé. */
export function source(name, release = WINDOWS_RELEASE) {
  if (release && (name === "latest.yml" || name === `kayzen-flux-${release}-win-x64.exe`)) {
    return `${GITHUB}v${release}/${name}`;
  }
  if (name === `kayzen-flux-${ANDROID_RELEASE}-android.apk`) return `${GITHUB}android-v${ANDROID_RELEASE}/${name}`;
  return ORIGIN + name;
}
