// Vakit ayetleri: seçilmiş ayetlerin Arapça metnini (Uthmani), Diyanet İşleri meali (quran.com
// çeviri 77) ve Saheeh International (20) İngilizce mealini quran.com API v4'ten çekip
// lib/features/ayet_duvar/data/vakit_ayetleri.dart dosyasına gömer.
// Çalıştırma: node tool/vakit_ayetleri_cek.js
const fs = require('fs');
const path = require('path');

// Vakte göre tema: sabah (umut, aydınlık), öğle (namaz, sabır, zikir), ikindi (zaman, orta namaz),
// akşam (tesbih, tefekkür), yatsı (gece, dinlenme, dua, bağışlanma).
const LISTE = {
  imsak: ['94:5-6', '93:4-5', '11:114', '30:17', '6:96', '2:186', '13:28', '17:78', '94:7-8', '20:130', '81:18'],
  ogle: ['2:153', '2:45', '29:45', '62:10', '2:152', '3:139', '8:46', '33:41', '4:103', '20:14', '2:3', '39:10', '16:97'],
  ikindi: ['2:238', '103:1-3', '50:39', '40:55', '20:132', '31:17', '76:25', '18:46', '3:133', '2:157', '11:115'],
  aksam: ['3:190', '3:191', '7:205', '33:42', '59:22', '3:26', '36:40', '10:6', '17:12', '6:59', '57:4', '67:1'],
  yatsi: ['25:47', '78:9-10', '17:79', '51:17-18', '39:53', '2:201', '3:8', '25:74', '32:16', '9:51', '25:63', '93:1-3'],
};

const temizle = (t) =>
  t
    .replace(/<sup[^>]*>.*?<\/sup>/g, '')
    .replace(/<[^>]+>/g, '')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&amp;/g, '&')
    .replace(/\s+/g, ' ')
    .trim();

// Arapça ayet sonu işareti: ﴿١٥٣﴾
const ayetSonu = (n) => ' \uFD3F' + String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]) + '\uFD3E';

// Meal sonundaki ";" veya "," noktaya çevrilir (tek başına okununca yarım kalmasın).
const bitir = (t) => t.replace(/[;,:]\s*$/, '.');

async function cekAralik(key) {
  const [s, aralik] = key.split(':');
  const [bas, son] = aralik.split('-').map(Number);
  const parcalar = [];
  for (let n = bas; n <= (son || bas); n++) {
    parcalar.push(await cek(`${s}:${n}`));
    await bekle(250);
  }
  return {
    sure: Number(s),
    bas,
    son: son || bas,
    ar: parcalar.map((p, i) => p.ar + ayetSonu(bas + i)).join(' '),
    tr: bitir(parcalar.map((p) => p.tr).join(' ')),
    en: bitir(parcalar.map((p) => p.en).join(' ')),
  };
}

const bekle = (ms) => new Promise((r) => setTimeout(r, ms));

async function cek(key) {
  const url = `https://api.quran.com/api/v4/verses/by_key/${key}?translations=77,20&fields=text_uthmani`;
  for (let i = 0; i < 4; i++) {
    const r = await fetch(url, { headers: { Accept: 'application/json' } });
    if (r.ok) {
      const v = (await r.json()).verse;
      const tr = v.translations.find((t) => t.resource_id === 77);
      const en = v.translations.find((t) => t.resource_id === 20);
      return { key, ar: v.text_uthmani, tr: temizle(tr.text), en: temizle(en.text) };
    }
    await bekle(1500 * (i + 1));
  }
  throw new Error('alınamadı: ' + key);
}

const dartStr = (s) => "'" + s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$') + "'";

(async () => {
  const MAX = 280; // duvar kâğıdına sığsın: daha uzun mealler alınmaz
  let out = `// OTOMATİK ÜRETİLDİ: node tool/vakit_ayetleri_cek.js (elle düzenlemeyin).
// Kaynak: quran.com API v4. Arapça: text_uthmani. Türkçe: Diyanet İşleri (77).
// İngilizce: Saheeh International (20). Meali ${MAX} karakteri aşan ayetler alınmadı.

import '../models/vakit_ayeti.dart';

const Map<AyetVakti, List<VakitAyeti>> kVakitAyetleri = {
`;
  const atlanan = [];
  for (const [vakit, keys] of Object.entries(LISTE)) {
    out += `  AyetVakti.${vakit}: [\n`;
    for (const k of keys) {
      const a = await cekAralik(k);
      if (a.tr.length > MAX || a.en.length > MAX + 40) {
        atlanan.push(`${vakit} ${k} (${a.tr.length})`);
        continue;
      }
      const sonParam = a.son !== a.bas ? `, ayetSon: ${a.son}` : '';
      out += `    VakitAyeti(sure: ${a.sure}, ayet: ${a.bas}${sonParam}, ar: ${dartStr(a.ar)}, tr: ${dartStr(a.tr)}, en: ${dartStr(a.en)}),\n`;
    }
    out += '  ],\n';
  }
  out += '};\n';
  const hedef = path.join(__dirname, '..', 'lib', 'features', 'ayet_duvar', 'data', 'vakit_ayetleri.dart');
  fs.mkdirSync(path.dirname(hedef), { recursive: true });
  fs.writeFileSync(hedef, out);
  console.log('yazıldı:', hedef);
  console.log('atlanan:', atlanan.join(', ') || 'yok');
})();
