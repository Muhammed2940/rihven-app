#!/usr/bin/env node
// Çevrimdışı harita paketi üretici.
//
// KENDİ karo sunucumuzdan (ör. kendi çalıştırdığımız tileserver-gl) verilen sınırlar ve zoom
// aralığındaki karoları çeker, {z}/{x}/{y}.png biçiminde zip'ler, sha256 hesaplar ve manifest
// girdisi yazar.
//
// OSM Tile Usage Policy toplu indirmeyi yasakladığı için tile.openstreetmap.org ve
// *.openstreetmap.org kaynakları REDDEDİLİR.
//
// Kullanım:
//   node tool/offline_map/pack_from_server.js \
//     --source http://localhost:8080/styles/osm-bright/{z}/{x}/{y}.png \
//     --id mekke --name-tr Mekke --name-en Makkah --name-ar "مكة" \
//     --bounds 21.35,39.75,21.50,39.92 --min-zoom 12 --max-zoom 17 \
//     --version 1 --base-url https://rihven.app/maps --out ./out [--rate 20]
//
// Bağımlılık yok: yalnız Node 18+ (fetch) ve sistemdeki `zip` komutu ya da `tar` (bsdtar, -a).
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

function args() {
  const out = {};
  const a = process.argv.slice(2);
  for (let i = 0; i < a.length; i++) {
    if (!a[i].startsWith('--')) continue;
    out[a[i].slice(2)] = a[i + 1];
    i++;
  }
  return out;
}

function fail(msg) {
  console.error('HATA: ' + msg);
  process.exit(1);
}

const o = args();
for (const k of ['source', 'id', 'bounds', 'min-zoom', 'max-zoom', 'version', 'base-url', 'out']) {
  if (!o[k]) fail(`--${k} gerekli (başlık yorumuna bakın)`);
}
if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(o.id)) fail('--id yalnız küçük harf, rakam, - ve _ içerebilir');
for (const k of ['source', 'base-url']) {
  let u;
  try {
    u = new URL(o[k].replace(/\{[zxy]\}/g, '0'));
  } catch {
    fail(`--${k} geçerli bir URL değil`);
  }
  const h = u.hostname.toLowerCase();
  if (h === 'openstreetmap.org' || h.endsWith('.openstreetmap.org')) {
    fail('OSM karo sunucusundan toplu indirme OSM Tile Usage Policy ile yasaktır. Kendi tile sunucunuzu kullanın.');
  }
}
if (!/\{z\}/.test(o.source) || !/\{x\}/.test(o.source) || !/\{y\}/.test(o.source)) fail('--source {z}/{x}/{y} içermeli');

const [minLat, minLon, maxLat, maxLon] = o.bounds.split(',').map(Number);
if ([minLat, minLon, maxLat, maxLon].some((v) => !Number.isFinite(v)) || minLat >= maxLat || minLon >= maxLon) {
  fail('--bounds minLat,minLon,maxLat,maxLon biçiminde ve geçerli olmalı');
}
const minZoom = parseInt(o['min-zoom'], 10);
const maxZoom = parseInt(o['max-zoom'], 10);
const version = parseInt(o.version, 10);
if (!(minZoom >= 0 && maxZoom <= 19 && minZoom <= maxZoom) || !(version >= 1)) fail('zoom/sürüm geçersiz');
const rate = Math.max(1, Math.min(200, parseFloat(o.rate || '20'))); // saniyedeki istek sayısı üst sınırı

const lon2x = (lon, z) => Math.floor(((lon + 180) / 360) * 2 ** z);
const lat2y = (lat, z) => {
  const r = (lat * Math.PI) / 180;
  return Math.floor(((1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2) * 2 ** z);
};

const tiles = [];
for (let z = minZoom; z <= maxZoom; z++) {
  const x0 = lon2x(minLon, z), x1 = lon2x(maxLon, z);
  const y0 = lat2y(maxLat, z), y1 = lat2y(minLat, z);
  for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) tiles.push([z, x, y]);
}
console.log(`${tiles.length} karo indirilecek (hız sınırı ${rate}/sn).`);

(async () => {
  const work = path.resolve(o.out, `${o.id}-v${version}-tiles`);
  fs.rmSync(work, { recursive: true, force: true });
  fs.mkdirSync(work, { recursive: true });
  const gap = 1000 / rate;
  let last = 0, done = 0, missing = 0;
  for (const [z, x, y] of tiles) {
    const wait = last + gap - Date.now();
    if (wait > 0) await new Promise((r) => setTimeout(r, wait));
    last = Date.now();
    const url = o.source.replace('{z}', z).replace('{x}', x).replace('{y}', y);
    let ok = false;
    for (let attempt = 0; attempt < 3 && !ok; attempt++) {
      try {
        const res = await fetch(url, { headers: { 'User-Agent': 'rihven-offline-map-packer/1.0' } });
        if (res.status === 404) break;
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const buf = Buffer.from(await res.arrayBuffer());
        const dir = path.join(work, String(z), String(x));
        fs.mkdirSync(dir, { recursive: true });
        fs.writeFileSync(path.join(dir, `${y}.png`), buf);
        ok = true;
      } catch (e) {
        await new Promise((r) => setTimeout(r, 1000 * (attempt + 1)));
      }
    }
    if (!ok) missing++;
    if (++done % 500 === 0) console.log(`${done}/${tiles.length}`);
  }
  if (missing) console.warn(`Uyarı: ${missing} karo alınamadı/boş.`);
  if (missing === tiles.length) fail('Hiç karo alınamadı.');

  const zipPath = path.resolve(o.out, `${o.id}-v${version}.zip`);
  fs.rmSync(zipPath, { force: true });
  let r = spawnSync('zip', ['-qr', zipPath, '.'], { cwd: work });
  if (r.error || r.status !== 0) r = spawnSync('tar', ['-a', '-cf', zipPath, '.'], { cwd: work });
  if (r.error || r.status !== 0) fail('zip üretilemedi (sistemde `zip` veya bsdtar gerekli).');

  const sha = crypto.createHash('sha256').update(fs.readFileSync(zipPath)).digest('hex');
  const name = { tr: o['name-tr'] || o.id, en: o['name-en'] || o.id, ar: o['name-ar'] || o.id };
  const entry = {
    id: o.id,
    name,
    version,
    bytes: fs.statSync(zipPath).size,
    url: `${o['base-url'].replace(/\/$/, '')}/${path.basename(zipPath)}`,
    sha256: sha,
    bounds: [minLat, minLon, maxLat, maxLon],
    minZoom,
    maxZoom,
    attribution: '© OpenStreetMap contributors',
  };
  const entryPath = path.resolve(o.out, `${o.id}-v${version}.manifest-entry.json`);
  fs.writeFileSync(entryPath, JSON.stringify(entry, null, 2));
  console.log('Zip     :', zipPath);
  console.log('Manifest:', entryPath);
  console.log(JSON.stringify(entry, null, 2));
  console.log('Bu girdiyi manifest.json içindeki "packs" dizisine ekleyin.');
})();
