// Çeviri (POST /ceviri): Cloudflare Workers AI, @cf/meta/m2m100-1.2b.
//
// İstek: Authorization: Bearer <Firebase ID token>   {"q": "...", "source": "tr", "target": "ar"}
// Yanıt: 200 {"ceviri": "..."}; 422 yer tutucu (⟦Tn⟧) bozuldu; 429 hız sınırı / ücretsiz kota.
// 200 dışı her yanıtta uygulama cihazdaki modele düşer.
//
// METİN LOGLANMAZ ve saklanmaz.
// Hız sınırı bellek içi (isolate başına, en iyi çaba): KV yazım sınırı (günde 1000) yüzünden
// kalıcı sayaç tutulmaz. Kesin tavan Workers AI'ın günlük ücretsiz kotasıdır.

export const MODEL = '@cf/meta/m2m100-1.2b';
export const MAX_Q = 3000;
export const LIMIT_PER_MINUTE = 20;
const DILLER = new Set(['tr', 'en', 'ar']);
const PARCA = 500;

const sayac = new Map();

/** Son 60 sn'de kullanıcı başına en çok [LIMIT_PER_MINUTE] istek. */
export function izinVar(uid, simdi = Date.now()) {
  if (sayac.size > 5000) sayac.clear();
  const son = (sayac.get(uid) ?? []).filter((t) => simdi - t < 60_000);
  const ok = son.length < LIMIT_PER_MINUTE;
  if (ok) son.push(simdi);
  sayac.set(uid, son);
  return ok;
}

export function gecerli(b) {
  return typeof b?.q === 'string' && b.q.trim().length > 0 && b.q.length <= MAX_Q
    && DILLER.has(b.source) && DILLER.has(b.target) && b.source !== b.target;
}

/** Model uzun metni kırpar: satır ve cümle sınırlarından [PARCA] karakterlik parçalar. */
export function parcala(q, boy = PARCA) {
  const out = [];
  for (const satir of q.split('\n')) {
    let parca = '';
    for (const cumle of satir.split(/(?<=[.!?؟])\s+/)) {
      if (parca && parca.length + cumle.length + 1 > boy) {
        out.push({ metin: parca, ayrac: ' ' });
        parca = '';
      }
      parca = parca ? `${parca} ${cumle}` : cumle;
    }
    out.push({ metin: parca, ayrac: '\n' });
  }
  return out;
}

const yerTutucular = (s) => [...s.matchAll(/⟦\s*T(\d+)\s*⟧/g)].map((m) => m[1]).sort().join();

/** Her ⟦Tn⟧ çıktıda da aynı sayıda olmalı, artık ⟦ ⟧ kalmamalı. */
export function korunduMu(girdi, cikti) {
  const say = (s) => (s.match(/[⟦⟧]/g) ?? []).length;
  return yerTutucular(girdi) === yerTutucular(cikti) && say(girdi) === say(cikti);
}

const json = (status, body) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8' } });

export async function handleCeviri(request, env, { uid, claims }) {
  if (claims?.firebase?.sign_in_provider === 'anonymous') return json(403, { error: 'anonymous' });
  if (!izinVar(uid)) return json(429, { error: 'rate_limit' });
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_body' });
  }
  if (!gecerli(body)) return json(400, { error: 'bad_request' });
  try {
    const sonuc = await Promise.all(parcala(body.q).map(async (p) => {
      if (!p.metin.trim()) return p.metin + p.ayrac;
      const r = await env.AI.run(MODEL, { text: p.metin, source_lang: body.source, target_lang: body.target });
      const t = r?.translated_text;
      if (typeof t !== 'string' || !t.trim()) throw new Error('empty');
      return t.trim() + p.ayrac;
    }));
    const ceviri = sonuc.join('').replace(/\n$/, '');
    if (!korunduMu(body.q, ceviri)) return json(422, { error: 'placeholder' });
    return json(200, { ceviri });
  } catch (e) {
    // Hata iletisi girdiyi içerebilir: yalnız sınıflandırılır, yazılmaz.
    const kota = /4006|3040|neurons|quota|allocation|capacity|rate.?limit|429/i.test(String(e?.message));
    console.error('ceviri', kota ? 'kota' : 'hata');
    return kota ? json(429, { error: 'quota' }) : json(502, { error: 'upstream' });
  }
}
