// Siyer Atlası: assets/siyer/siyer_tr.json içindeki durakların "ayet" anahtarları için
// Arapça (Uthmani) ve Diyanet meali (quran.com, çeviri 77) çekilip
// assets/siyer/siyer_ayetler.json dosyasına yazılır. Çalıştırma: node tool/siyer_ayet_cek.js
const fs = require('fs');
const path = require('path');

const kok = path.join(__dirname, '..', 'assets', 'siyer');
const veri = JSON.parse(fs.readFileSync(path.join(kok, 'siyer_tr.json'), 'utf8'));
const bekle = (ms) => new Promise((r) => setTimeout(r, ms));
const temizle = (t) =>
  t.replace(/<sup[^>]*>.*?<\/sup>/g, '').replace(/<[^>]+>/g, '').replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim();
const ayetSonu = (n) => ' \uFD3F' + String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]) + '\uFD3E';

// Arapçada hareke sırası kaynağa göre değişebildiği için eşleştirme harekesiz yapılır (kelime bazında).
const sade = (w) =>
  w.replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]/g, '').replace(/[ٱأإآ]/g, 'ا').replace(/ى/g, 'ي');
function kesArapca(t, [b, e]) {
  const k = t.split(' ');
  const ks = k.map(sade);
  const bul = (m, from) => {
    const mw = m.split(' ').map(sade);
    for (let i = from; i <= ks.length - mw.length; i++) if (mw.every((x, j) => ks[i + j] === x)) return i + mw.length - 1;
    return -1;
  };
  const bs = b.split(' ').length;
  const i = bul(b, 0) - bs + 1;
  if (i < 0) throw new Error('Arapça kesit bulunamadı: ' + b);
  const j = e == null ? k.length - 1 : bul(e, i);
  if (j < 0) throw new Error('Arapça kesit sonu bulunamadı: ' + e);
  return k.slice(i, j + 1).join(' ');
}

async function cek(key) {
  for (let i = 0; i < 4; i++) {
    const r = await fetch(`https://api.quran.com/api/v4/verses/by_key/${key}?translations=77&fields=text_uthmani`);
    if (r.ok) {
      const v = (await r.json()).verse;
      return { ar: v.text_uthmani, tr: temizle(v.translations[0].text) };
    }
    await bekle(1500 * (i + 1));
  }
  throw new Error('alınamadı ' + key);
}

(async () => {
  const out = {};
  for (const d of veri.duraklar) {
    if (!d.ayet || out[d.ayet]) continue;
    const [s, aralik] = d.ayet.split(':');
    const [bas, son] = aralik.split('-').map(Number);
    const ar = [], tr = [];
    for (let n = bas; n <= (son || bas); n++) {
      const a = await cek(`${s}:${n}`);
      ar.push(a.ar + ayetSonu(n));
      // Diyanet (77) bazı ardışık ayetlerde birleşik meali her ayete tekrar yazıyor: tekrarı atla.
      if (!tr.length || !tr[tr.length - 1].endsWith(a.tr)) tr.push(a.tr);
      await bekle(250);
    }
    let arM = ar.join(' '), trM = tr.join(' ');
    // Uzun ayetlerde yalnız ilgili kesit: [başlangıç, bitiş|null].
    const kes = (t, [b, e]) => {
      const i = t.indexOf(b);
      if (i < 0) throw new Error('kesit bulunamadı: ' + b);
      const j = e == null ? t.length : t.indexOf(e, i) + e.length;
      return t.slice(i, j).trim();
    };
    if (d.ayetKesit) {
      arM = kesArapca(arM, d.ayetKesit.ar);
      trM = kes(trM, d.ayetKesit.tr);
    }
    out[d.ayet] = { ar: arM, tr: trM, kesit: !!d.ayetKesit };
    console.log(d.ayet, '|', out[d.ayet].tr);
  }
  fs.writeFileSync(path.join(kok, 'siyer_ayetler.json'), JSON.stringify(out, null, 1));
})();
