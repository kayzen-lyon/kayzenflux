import { afterEach, describe, expect, it, vi } from 'vitest';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import worker from '../worker.js';
import { WINDOWS_RELEASE, source } from '../relais.js';
import { VERSION_WINDOWS } from '../src/donnees.mjs';

const GITHUB = 'https://github.com/kayzen-lyon/kayzenflux/releases/download/';
const IONOS = 'http://telechargements.kayzen-lyon.com/';
const env = { ASSETS: { fetch: async () => new Response('page') } };
const demander = (chemin, init) => worker.fetch(new Request(`https://flux.kayzen-lyon.com${chemin}`, init), env);

describe('relais des téléchargements (worker.js)', () => {
  afterEach(() => vi.unstubAllGlobals());

  it('sert la version Windows et son annonce depuis GitHub, le reste depuis IONOS', () => {
    const exe = `kayzen-flux-${WINDOWS_RELEASE}-win-x64.exe`;
    expect(source(exe)).toBe(`${GITHUB}v${WINDOWS_RELEASE}/${exe}`);
    expect(source('latest.yml')).toBe(`${GITHUB}v${WINDOWS_RELEASE}/latest.yml`);
    for (const f of ['kayzen-flux-1.0.0-win-x64.exe', 'latest-mac.yml', 'latest-linux.yml', 'kayzen-flux-1.0.0-android.apk']) expect(source(f)).toBe(IONOS + f);
  });

  it('revient à la 1.0 quand aucune version GitHub n’est déclarée', () => {
    expect(source('latest.yml', null)).toBe(`${IONOS}latest.yml`);
  });

  it('annonce la même version que le site et que la page de téléchargement', () => {
    expect(WINDOWS_RELEASE).toBe(VERSION_WINDOWS);
    expect(readFileSync(join(import.meta.dirname, '../public/assets/config.js'), 'utf8')).toContain(`kayzen-flux-${WINDOWS_RELEASE}-win-x64.exe`);
  });

  it('transmet la reprise partielle et la réponse 206', async () => {
    const appel = vi.fn(async () => new Response('abc', { status: 206, headers: { 'content-range': 'bytes 0-2/9', 'set-cookie': 'x=1' } }));
    vi.stubGlobal('fetch', appel);
    const r = await demander(`/updates/kayzen-flux-${WINDOWS_RELEASE}-win-x64.exe`, { headers: { range: 'bytes=0-2' } });
    expect(appel.mock.calls[0][1].headers.get('range')).toBe('bytes=0-2');
    expect(r.status).toBe(206);
    expect(r.headers.get('content-range')).toBe('bytes 0-2/9');
    expect(r.headers.get('set-cookie')).toBeNull();
  });

  it('refuse l’écriture et laisse les autres pages au site', async () => {
    expect((await demander('/updates/latest.yml', { method: 'POST' })).status).toBe(405);
    expect(await (await demander('/')).text()).toBe('page');
  });
});
