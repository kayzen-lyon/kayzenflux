package fr.kayzen.flux.core;

import java.net.ConnectException;
import java.net.SocketException;
import java.net.SocketTimeoutException;
import java.net.UnknownHostException;

/** Messages d'erreur : ce qui se passe, puis quoi faire. Jamais le texte anglais du moteur. */
public final class Errors {
    static final String OFFLINE = "Connexion interrompue. Vérifiez votre Wi-Fi ou vos données mobiles, puis réessayez.";
    static final String FULL = "Le téléphone manque de place. Libérez de l’espace, puis réessayez.";
    private static final String UNKNOWN = "Ce lien n’a pas pu être lu. Vérifiez qu’il s’ouvre dans votre navigateur, puis mettez à jour yt-dlp en bas de l’écran.";

    private Errors() {}

    /** Erreur écrite par yt-dlp. */
    public static String fromEngine(String stderr) {
        if (Drm.isDrmError(stderr)) return Drm.MESSAGE;
        String err = stderr == null ? "" : stderr;
        if (has(err, "No space left", "ENOSPC", "Errno 28")) return FULL;
        if (has(err, "Unsupported URL")) return "Ce site n’est pas pris en charge. Essayez le lien direct de la vidéo ou de la musique.";
        if (has(err, "Private video", "Sign in", "login required", "members-only")) return "Ce contenu est privé ou demande une connexion : il ne peut pas être téléchargé.";
        if (has(err, "Video unavailable", "HTTP Error 404", "has been removed")) return "Ce contenu n’existe plus ou n’est pas disponible dans votre pays.";
        if (has(err, "HTTP Error 429", "Too Many Requests")) return "Le site limite les demandes. Attendez quelques minutes, puis réessayez.";
        if (has(err, "name resolution", "No address associated", "timed out", "Network is unreachable", "Connection refused", "Connection reset")) return OFFLINE;
        return UNKNOWN;
    }

    /** Erreur de l'application. Nos propres messages sont déjà en français ; ceux du système ne le sont pas. */
    public static String fromException(Throwable e) {
        for (Throwable t = e; t != null; t = t.getCause()) {
            if (t instanceof UnknownHostException || t instanceof ConnectException || t instanceof SocketTimeoutException || t instanceof SocketException) return OFFLINE;
            if (has(String.valueOf(t.getMessage()), "ENOSPC", "No space left")) return FULL;
        }
        String message = e.getMessage();
        return e.getClass() == java.io.IOException.class && e.getCause() == null && message != null && !has(message, ": E", "failed")
            ? message : "L’opération n’a pas abouti. Fermez l’application, rouvrez-la, puis réessayez.";
    }

    private static boolean has(String text, String... parts) {
        for (String part : parts) if (text.contains(part)) return true;
        return false;
    }
}
