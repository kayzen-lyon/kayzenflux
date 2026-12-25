#!/usr/bin/env node
/**
 * Télécharge les programmes livrés avec l'application Windows, vérifie leur empreinte
 * publiée et écrit le manifeste que l'application contrôle au démarrage.
 *
 *   node tool/fetch-tools.mjs            → packaging/tools/{bin,mpv}
 *
 * yt-dlp (Unlicense), FFmpeg (GPL, programme séparé), Deno (MIT) : fichiers officiels non modifiés.
 * libmpv (LGPL) : version épinglée, sans composant GPL, à la place de celle du paquet Flutter.
 */
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..', 'packaging', 'tools');
const bin = join(root, 'bin');
const mpv = join(root, 'mpv');
const tmp = join(root, 'tmp');
const TAR = join(process.env.SystemRoot ?? 'C:\\Windows', 'System32', 'tar.exe');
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
  else execFileSync(TAR, ['-xf', file, '-C', dir]);
  return dir;
}

const find = (dir, name) =>
  readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && entry.name === name)
    .map((entry) => join(entry.parentPath, entry.name))[0];

async function ytdlp() {
  const base = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/';
  const [sums, exe] = await Promise.all([get(`${base}SHA2-256SUMS`), get(`${base}yt-dlp.exe`)]);
  writeFileSync(join(bin, 'yt-dlp.exe'), check(exe, published(sums.toString(), 'yt-dlp.exe'), 'yt-dlp.exe'));
}

async function ffmpeg() {
  const name = 'ffmpeg-master-latest-win64-gpl-shared.zip';
  const base = 'https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/';
  const [sums, zip] = await Promise.all([get(`${base}checksums.sha256`), get(base + name)]);
  const dir = unpack(check(zip, published(sums.toString(), name), name), name);
  const from = dirname(find(dir, 'ffmpeg.exe'));
  for (const file of readdirSync(from).filter((f) => f !== 'ffplay.exe')) copyFileSync(join(from, file), join(bin, file));
  copyFileSync(find(dir, 'LICENSE.txt'), join(bin, 'FFMPEG-LICENSE.txt'));
}

async function deno() {
  const name = 'deno-x86_64-pc-windows-msvc.zip';
  const base = 'https://github.com/denoland/deno/releases/latest/download/';
  const [sum, zip] = await Promise.all([get(`${base}${name}.sha256sum`), get(base + name)]);
  copyFileSync(join(unpack(check(zip, /[a-f0-9]{64}/i.exec(sum.toString())?.[0], name), name), 'deno.exe'), join(bin, 'deno.exe'));
}

async function libmpv() {
  const dir = unpack(check(await get(MPV.url), MPV.sha256, 'libmpv'), 'libmpv.7z');
  copyFileSync(find(dir, 'libmpv-2.dll'), join(mpv, 'libmpv-2.dll'));
}

rmSync(root, { recursive: true, force: true });
for (const dir of [bin, mpv, tmp]) mkdirSync(dir, { recursive: true });
await Promise.all([ytdlp(), ffmpeg(), deno(), libmpv()]);

const version = (exe, args, pattern) => pattern.exec(execFileSync(join(bin, exe), args, { encoding: 'utf8' }))?.[1] ?? '';
const files = Object.fromEntries(
  readdirSync(bin).filter((name) => /\.(exe|dll)$/i.test(name)).sort().map((name) => [name, sha256(readFileSync(join(bin, name)))]),
);
const manifest = {
  ytdlpVersion: version('yt-dlp.exe', ['--ignore-config', '--version'], /^(\S+)/),
  ffmpegVersion: version('ffmpeg.exe', ['-version'], /version (\S+)/),
  files,
};
writeFileSync(join(bin, 'manifest.json'), JSON.stringify(manifest, null, 2));
rmSync(tmp, { recursive: true, force: true });
if (!existsSync(join(mpv, 'libmpv-2.dll'))) throw new Error('libmpv manquante');
process.stdout.write(`yt-dlp ${manifest.ytdlpVersion}, ffmpeg ${manifest.ffmpegVersion}, ${Object.keys(files).length} fichiers.\n`);
