#!/usr/bin/env node
/**
 * Télécharge les programmes livrés avec l'application, vérifie leur empreinte
 * publiée et écrit le manifeste que l'application contrôle au démarrage.
 *
 *   node tool/fetch-tools.mjs [win-x64 | linux-x64 | mac-arm64 | mac-x64]   → packaging/tools/{bin,mpv}
 *
 * yt-dlp (Unlicense), FFmpeg (GPL, programme séparé), Deno (MIT) : fichiers officiels non modifiés.
 * libmpv pour Windows (LGPL) : version épinglée, sans composant GPL, à la place de celle du paquet Flutter.
 * whisper.cpp pour macOS (MIT) : compilé ici depuis la source épinglée, faute de programme officiel.
 */
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { chmodSync, copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync } from 'node:zlib';

const TARGETS = {
  'win-x64': { ytdlp: 'yt-dlp.exe', deno: 'deno-x86_64-pc-windows-msvc.zip', exe: '.exe' },
  'linux-x64': { ytdlp: 'yt-dlp_linux', deno: 'deno-x86_64-unknown-linux-gnu.zip', exe: '' },
  'mac-arm64': {
    ytdlp: 'yt-dlp_macos', deno: 'deno-aarch64-apple-darwin.zip', exe: '', arch: 'arm64', cmake: 'arm64',
    ffmpeg: '8923876afa8db5585022d7860ec7e589af192f441c56793971276d450ed3bbfa', ffprobe: 'd986a8ec7b030899fe66a8a288ed809a3543338705a3ce178cfb85869c5d80be',
  },
  'mac-x64': {
    ytdlp: 'yt-dlp_macos', deno: 'deno-x86_64-apple-darwin.zip', exe: '', arch: 'x64', cmake: 'x86_64',
    ffmpeg: '929b375c1182d956c51f7ac25e0b2b0411fb01f6f407aa15c9758efeb4242106', ffprobe: 'd4da574d6e2e197bd259b47d69cf262df9e312af24ad960444f6d806d3d4c186',
  },
};
const target = process.argv[2] ?? 'win-x64';
const conf = TARGETS[target];
if (!conf) throw new Error(`Plateforme inconnue : ${target}. Choix : ${Object.keys(TARGETS).join(', ')}`);
const windows = target === 'win-x64', mac = target.startsWith('mac-');

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..', 'packaging', 'tools');
const bin = join(root, 'bin');
const mpv = join(root, 'mpv');
const tmp = join(root, 'tmp');
const TAR = windows ? join(process.env.SystemRoot ?? 'C:\\Windows', 'System32', 'tar.exe') : 'tar';
const WHISPER = { tag: 'b5454', commit: 'd1be6fde11ac6e0407606b4e42fe72d34add8037' };
const MPV = {
  url: 'https://github.com/media-kit/libmpv-win32-video-cmake/releases/download/20261123/mpv-dev-x86_64-20261123-git-b0841e8c4d.7z',
  sha256: '437191bc801cd6f9f87c24e79a7f4afd117d07f609d196184a031634bcc1dcd3',
};

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');

async function get(url) {
  for (let attempt = 1; ; attempt++) {
    try {
      const res = await fetch(url, { redirect: 'follow' });
      if (!res.ok) throw new Error(`${res.status} pour ${url}`);
      return Buffer.from(await res.arrayBuffer());
    } catch (error) {
      if (attempt === 3) throw error;
      await new Promise((done) => setTimeout(done, attempt * 3000));
    }
  }
}

function check(buf, expected, name) {
  const got = sha256(buf);
  if (!expected) throw new Error(`Empreinte publiée introuvable pour ${name}`);
  if (got !== expected.toLowerCase()) throw new Error(`Empreinte SHA-256 invalide pour ${name} : ${got}`);
  process.stdout.write(`  ✓ ${name} ${got.slice(0, 16)}…\n`);
  return buf;
}

const published = (text, name) => text.split('\n').map((line) => line.trim().split(/\s+\*?/)).find((parts) => parts[1] === name)?.[0];

function unpack(buf, name) {
  const dir = join(tmp, name.replace(/\W/g, '_'));
  mkdirSync(dir, { recursive: true });
  const file = join(tmp, name);
  writeFileSync(file, buf);
  // cmake lit aussi les archives 7z, que le tar de Windows 10 ne connaît pas.
  if (name.endsWith('.7z')) execFileSync(process.env.CMAKE ?? 'cmake', ['-E', 'tar', 'xf', file], { cwd: dir });
  // Le tar de Linux ne lit pas les .zip.
  else if (name.endsWith('.zip') && !windows) execFileSync('unzip', ['-q', file, '-d', dir]);
  else execFileSync(TAR, ['-xf', file, '-C', dir]);
  return dir;
}

const find = (dir, name) =>
  readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && entry.name === name)
    .map((entry) => join(entry.parentPath, entry.name))[0];

async function ytdlp() {
  const base = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/';
  const [sums, exe] = await Promise.all([get(`${base}SHA2-256SUMS`), get(base + conf.ytdlp)]);
  writeFileSync(join(bin, `yt-dlp${conf.exe}`), check(exe, published(sums.toString(), conf.ytdlp), conf.ytdlp));
}

/** Programmes statiques d'ffmpeg-static 6.1.1 (GPL), empreintes publiées par GitHub et épinglées ici. */
async function ffmpegMac() {
  const base = 'https://github.com/eugeneware/ffmpeg-static/releases/download/b6.1.1/';
  await Promise.all(['ffmpeg', 'ffprobe'].map(async (tool) => {
    const name = `${tool}-darwin-${conf.arch}.gz`;
    writeFileSync(join(bin, tool), gunzipSync(check(await get(base + name), conf[tool], name)));
  }));
  writeFileSync(join(bin, 'FFMPEG-LICENSE.txt'), await get(`${base}darwin-${conf.arch}.LICENSE`));
}

function whisperMac() {
  const src = join(tmp, 'whisper'), out = join(tmp, 'whisper-build');
  const run = (cmd, args) => execFileSync(cmd, args, { stdio: ['ignore', 'ignore', 'inherit'] });
  run('git', ['clone', '-q', '--depth', '1', '-b', WHISPER.tag, 'https://github.com/ggml-org/whisper.cpp.git', src]);
  const got = execFileSync('git', ['-C', src, 'rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
  if (got !== WHISPER.commit) throw new Error(`Source de whisper.cpp inattendue : ${got}`);
  run('cmake', ['-S', src, '-B', out, '-DCMAKE_BUILD_TYPE=Release', '-DBUILD_SHARED_LIBS=OFF', '-DGGML_NATIVE=OFF', '-DGGML_METAL=ON', '-DGGML_METAL_EMBED_LIBRARY=ON',
    '-DWHISPER_BUILD_TESTS=OFF', '-DWHISPER_BUILD_SERVER=OFF', `-DCMAKE_OSX_ARCHITECTURES=${conf.cmake}`, `-DCMAKE_SYSTEM_PROCESSOR=${conf.cmake}`, '-DCMAKE_OSX_DEPLOYMENT_TARGET=12.0']);
  run('cmake', ['--build', out, '--target', 'whisper-cli', '-j', '4']);
  copyFileSync(join(out, 'bin', 'whisper-cli'), join(bin, 'whisper-cli'));
  copyFileSync(join(src, 'LICENSE'), join(bin, 'WHISPER-LICENSE.txt'));
}

async function ffmpeg() {
  const name = windows ? 'ffmpeg-master-latest-win64-gpl-shared.zip' : 'ffmpeg-master-latest-linux64-gpl.tar.xz';
  const base = 'https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/';
  const [sums, zip] = await Promise.all([get(`${base}checksums.sha256`), get(base + name)]);
  const dir = unpack(check(zip, published(sums.toString(), name), name), name);
  const from = dirname(find(dir, `ffmpeg${conf.exe}`));
  for (const file of readdirSync(from).filter((f) => !f.startsWith('ffplay'))) copyFileSync(join(from, file), join(bin, file));
  copyFileSync(find(dir, 'LICENSE.txt'), join(bin, 'FFMPEG-LICENSE.txt'));
}

async function deno() {
  const name = conf.deno;
  const base = 'https://github.com/denoland/deno/releases/latest/download/';
  const [sum, zip] = await Promise.all([get(`${base}${name}.sha256sum`), get(base + name)]);
  copyFileSync(join(unpack(check(zip, /[a-f0-9]{64}/i.exec(sum.toString())?.[0], name), name), `deno${conf.exe}`), join(bin, `deno${conf.exe}`));
}

async function libmpv() {
  const dir = unpack(check(await get(MPV.url), MPV.sha256, 'libmpv'), 'libmpv.7z');
  copyFileSync(find(dir, 'libmpv-2.dll'), join(mpv, 'libmpv-2.dll'));
}

rmSync(root, { recursive: true, force: true });
for (const dir of [bin, mpv, tmp]) mkdirSync(dir, { recursive: true });
await Promise.all([ytdlp(), mac ? ffmpegMac() : ffmpeg(), deno(), windows && libmpv()]);
if (mac) whisperMac();
if (!windows) for (const name of readdirSync(bin).filter((n) => !n.endsWith('.txt'))) chmodSync(join(bin, name), 0o755);

const version = (exe, args, pattern) => pattern.exec(execFileSync(join(bin, exe), args, { encoding: 'utf8' }))?.[1] ?? '';
const files = Object.fromEntries(
  readdirSync(bin).filter((name) => (windows ? /\.(exe|dll)$/i.test(name) : !name.endsWith('.txt'))).sort().map((name) => [name, sha256(readFileSync(join(bin, name)))]),
);
const manifest = {
  ytdlpVersion: version(`yt-dlp${conf.exe}`, ['--ignore-config', '--version'], /^(\S+)/),
  // Un Mac Intel ne peut pas lancer le programme des Mac Apple : version de la source épinglée.
  ffmpegVersion: mac ? '6.1.1' : version(`ffmpeg${conf.exe}`, ['-version'], /version (\S+)/),
  files,
};
writeFileSync(join(bin, 'manifest.json'), JSON.stringify(manifest, null, 2));
rmSync(tmp, { recursive: true, force: true });
if (windows && !existsSync(join(mpv, 'libmpv-2.dll'))) throw new Error('libmpv manquante');
process.stdout.write(`yt-dlp ${manifest.ytdlpVersion}, ffmpeg ${manifest.ffmpegVersion}, ${Object.keys(files).length} fichiers.\n`);
