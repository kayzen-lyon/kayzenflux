#!/usr/bin/env node
/**
 * Fabrique l'installeur Windows : packaging/release/kayzen-flux-<version>-win-x64.exe et latest.yml.
 *
 *   node tool/fetch-tools.mjs
 *   flutter build windows --release
 *   node tool/package.mjs
 */
import { execFileSync } from 'node:child_process';
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const app = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const repo = resolve(app, '..', '..');
const pack = join(app, 'packaging');
const built = join(app, 'build', 'windows', 'x64', 'runner', 'Release');
const stage = join(pack, 'build', 'app');

const pubspec = /^version:\s*([\d.]+)/m.exec(readFileSync(join(app, 'pubspec.yaml'), 'utf8'))?.[1];
const declared = JSON.parse(readFileSync(join(pack, 'package.json'), 'utf8')).version;
const shown = /appVersion = '([^']+)'/.exec(readFileSync(join(app, 'lib', 'state', 'app.dart'), 'utf8'))?.[1];
if (pubspec !== declared || shown !== declared) throw new Error(`Versions différentes : pubspec ${pubspec}, installeur ${declared}, application ${shown}`);
if (!existsSync(join(built, 'kayzen-flux.exe'))) throw new Error('Lancez d’abord « flutter build windows --release ».');

/** Bibliothèques Visual C++ : absentes de certains Windows, à livrer à côté du programme. */
function runtime() {
  const vswhere = join(process.env['ProgramFiles(x86)'], 'Microsoft Visual Studio', 'Installer', 'vswhere.exe');
  const vs = execFileSync(vswhere, ['-latest', '-products', '*', '-property', 'installationPath'], { encoding: 'utf8' }).trim();
  const redist = join(vs, 'VC', 'Redist', 'MSVC');
  for (const version of readdirSync(redist).filter((v) => /^\d/.test(v)).sort().reverse()) {
    const x64 = join(redist, version, 'x64');
    const crt = existsSync(x64) && readdirSync(x64).find((d) => /^Microsoft\.VC\d+\.CRT$/.test(d));
    if (crt) return join(x64, crt);
  }
  throw new Error('Bibliothèques Visual C++ introuvables');
}

rmSync(join(pack, 'build'), { recursive: true, force: true });
rmSync(join(pack, 'release'), { recursive: true, force: true });
mkdirSync(join(stage, 'resources'), { recursive: true });
cpSync(built, stage, { recursive: true, filter: (from) => !/\.(pdb|lib|exp)$/i.test(from) });
copyFileSync(join(pack, 'tools', 'mpv', 'libmpv-2.dll'), join(stage, 'libmpv-2.dll'));
cpSync(join(pack, 'tools', 'bin'), join(stage, 'resources', 'bin'), { recursive: true });
copyFileSync(join(repo, 'LICENSE'), join(stage, 'resources', 'LICENSE.txt'));
copyFileSync(join(repo, 'THIRD_PARTY_LICENSES.md'), join(stage, 'resources', 'THIRD_PARTY_LICENSES.md'));
const crt = runtime();
for (const dll of ['msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll']) copyFileSync(join(crt, dll), join(stage, dll));
copyFileSync(join(repo, 'apps', 'desktop', 'build', 'icon.png'), join(pack, 'build', 'icon.png'));

if (!existsSync(join(pack, 'node_modules'))) execFileSync('npm ci --no-audit --no-fund', { cwd: pack, stdio: 'inherit', shell: true });
execFileSync('npx electron-builder --win nsis --x64 --prepackaged build/app --publish never', {
  cwd: pack,
  stdio: 'inherit',
  shell: true,
  env: { ...process.env, ...(process.env.CSC_LINK || process.env.WIN_CSC_LINK ? {} : { CSC_IDENTITY_AUTO_DISCOVERY: 'false' }) },
});
rmSync(join(pack, 'build', 'app'), { recursive: true, force: true });
