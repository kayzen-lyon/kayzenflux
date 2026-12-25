/* Relais des téléchargements, voir relais.js. Un module séparé est nécessaire : Cloudflare
   n'accepte dans ce fichier-ci que des exports de type gestionnaire. */
import { ORIGIN, source } from "./relais.js";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const match = url.pathname.match(/^\/(?:telechargements|updates)\/(.*)$/);
    if (!match) return env.ASSETS.fetch(request);
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Méthode non autorisée", { status: 405, headers: { allow: "GET, HEAD" } });
    }
    const target = source(match[1]);
    const windows = !target.startsWith(ORIGIN);
    const headers = new Headers();
    for (const name of ["range", "if-none-match", "if-modified-since", "user-agent"]) {
      const value = request.headers.get(name);
      if (value) headers.set(name, value);
    }
    const response = await fetch(windows ? target : target + url.search, { method: request.method, headers, redirect: "follow" });
    if (!windows) return response;
    // Seuls les en-têtes utiles au téléchargement sont transmis.
    const out = new Headers({ "x-content-type-options": "nosniff" });
    for (const name of ["content-length", "content-range", "accept-ranges", "etag", "last-modified"]) {
      const value = response.headers.get(name);
      if (value) out.set(name, value);
    }
    if (match[1] === "latest.yml") {
      out.set("content-type", "text/yaml; charset=utf-8");
      out.set("cache-control", "no-cache");
    } else {
      out.set("content-type", "application/octet-stream");
      out.set("content-disposition", `attachment; filename="${match[1]}"`);
    }
    return new Response(response.body, { status: response.status, headers: out });
  },
};
