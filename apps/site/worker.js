/* Relais des téléchargements de KAYZEN Flux (équivalent des « rewrites » de
   apps/site/vercel.json) : /telechargements/* et /updates/* sont servis par
   telechargements.kayzen-lyon.com, joignable seulement en HTTP. Le reste du
   site est servi par les fichiers statiques. */
const ORIGIN = "http://telechargements.kayzen-lyon.com/";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const match = url.pathname.match(/^\/(?:telechargements|updates)\/(.*)$/);
    if (!match) return env.ASSETS.fetch(request);
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Méthode non autorisée", { status: 405, headers: { allow: "GET, HEAD" } });
    }
    const headers = new Headers();
    for (const name of ["range", "if-none-match", "if-modified-since", "user-agent"]) {
      const value = request.headers.get(name);
      if (value) headers.set(name, value);
    }
    return fetch(ORIGIN + match[1] + url.search, { method: request.method, headers, redirect: "follow" });
  },
};
