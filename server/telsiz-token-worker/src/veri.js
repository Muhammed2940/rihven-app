// Ortak veri ucu (GET /veri, kimlik doğrulamasız) ve Cron Trigger (*/30).
//
// Cron: MET Norway (CC BY 4.0) Mekke/Medine tahmini + saatte bir döviz kuru → KV `VERI`, tek anahtar.
// Çalışma başına en çok BİR KV yazımı: günde en çok 48 (ücretsiz sınır 1000).
// MET kuralları: ayırt edici User-Agent, Expires dolmadan istek yok, If-Modified-Since, 4 ondalık.
// KV'de ham yanıt değil kısaltılmış saatlik seri tutulur; "şimdiki" değerler her GET'te seriden
// hesaplanır. Bugünün en yüksek/en düşük/UV değeri çalışmalar arasında biriktirilir (MET yalnız
// ileriye dönük saat verir; akşam bakan kullanıcıda gündüzün en yükseği kaybolmasın).
// Yanıt sözleşmesi: lib/features/home/services/hava_durumu_service.dart.

export const USER_AGENT = 'Rihven/1.0.0 https://github.com/Muhammed2940/rihven-app';
export const SEHIRLER = { mekke: [21.4225, 39.8262], medine: [24.4672, 39.6111] };
export const KV_KEY = 'veri';
const MET_URL = 'https://api.met.no/weatherapi/locationforecast/2.0/complete';
const KUR_ARALIGI_MS = 55 * 60 * 1000;
/** Uygulamadaki kur listesi (lib/common/services/exchange_rate_service.dart), USD tabanlı. */
const KUR_KODLARI = ['TRY', 'SAR', 'EUR', 'GBP'];

/** Suudi Arabistan saati (UTC+3, yaz saati yok): UTC alanları yerel saati gösteren Date. */
const riyad = (ms) => new Date(ms + 3 * 3600 * 1000);
const gunAdi = (d) => d.toISOString().slice(0, 10);

/** MET yanıtını kısaltır (yalnız kullanılan alanlar). */
export function seriCikar(met) {
  return (met?.properties?.timeseries ?? []).map((e) => {
    const d = e.data ?? {};
    const a = d.instant?.details ?? {};
    const alti = d.next_6_hours;
    return {
      t: Date.parse(e.time),
      s: a.air_temperature,
      n: a.relative_humidity ?? 0,
      r: a.wind_speed ?? 0,
      u: a.ultraviolet_index_clear_sky ?? null,
      s1: d.next_1_hours?.summary?.symbol_code ?? null,
      s6: alti?.summary?.symbol_code ?? null,
      s12: d.next_12_hours?.summary?.symbol_code ?? null,
      h: !!d.next_1_hours,
      x: alti?.details?.air_temperature_max ?? null,
      i: alti?.details?.air_temperature_min ?? null,
    };
  }).filter((e) => Number.isFinite(e.t) && typeof e.s === 'number');
}

/** Riyad gününe göre en çok 5 gün. `sf`: simge diliminin 09:00'a uzaklığı (biriktirme için). */
export function gunlukler(seri, simdi) {
  const ilk = gunAdi(riyad(simdi));
  const gunler = new Map();
  for (const e of seri) {
    const yerel = riyad(e.t);
    const g = gunAdi(yerel);
    if (g < ilk) continue;
    if (!gunler.has(g)) gunler.set(g, []);
    gunler.get(g).push({ ...e, saat: yerel.getUTCHours() });
  }
  return [...gunler.keys()].sort().slice(0, 5).map((tarih) => {
    const sicaklik = [];
    let uv = null;
    let sembol = null;
    let sf = 99;
    for (const e of gunler.get(tarih)) {
      sicaklik.push(e.s);
      if (e.u != null) uv = Math.max(uv ?? 0, e.u);
      // Saatlik veri bittiyse 6 saatlik uçlar; gün sınırını aşan dilim alınmaz.
      if (!e.h && e.saat <= 18) {
        if (e.x != null) sicaklik.push(e.x);
        if (e.i != null) sicaklik.push(e.i);
      }
      const s = e.s6 ?? e.s1;
      const fark = Math.abs(e.saat - 9);
      if (s && fark < sf) {
        sf = fark;
        sembol = s;
      }
    }
    return { tarih, max: Math.max(...sicaklik), min: Math.min(...sicaklik), sembol: sembol ?? 'cloudy', uv, sf };
  });
}

/** Aynı günün önceki birikimiyle birleştirir. */
export function biriktir(onceki, yeni) {
  if (!yeni) return onceki ?? null;
  if (!onceki || onceki.tarih !== yeni.tarih) return yeni;
  const eskiSimge = onceki.sf <= yeni.sf;
  return {
    tarih: yeni.tarih,
    max: Math.max(onceki.max, yeni.max),
    min: Math.min(onceki.min, yeni.min),
    uv: onceki.uv == null ? yeni.uv : Math.max(onceki.uv, yeni.uv ?? 0),
    sembol: eskiSimge ? onceki.sembol : yeni.sembol,
    sf: Math.min(onceki.sf, yeni.sf),
  };
}

/** Bir şehrin yanıt nesnesi; veri yoksa null. */
export function sehirYaniti(sehir, simdi) {
  const seri = sehir?.seri;
  if (!seri?.length) return null;
  let an = seri[0];
  for (const e of seri) {
    if (e.t > simdi) break;
    an = e;
  }
  const gunler = gunlukler(seri, simdi);
  if (!gunler.length) return null;
  gunler[0] = biriktir(sehir.bugun, gunler[0]);
  return {
    sicaklik: an.s,
    nem: Math.round(an.n),
    ruzgar: Math.round(an.r * 36) / 10, // m/s → km/sa
    sembol: an.s1 ?? an.s6 ?? an.s12 ?? 'cloudy',
    gunler: gunler.map(({ sf, ...g }) => g),
  };
}

/** KV durumundan `/veri` gövdesi; iki şehir de hazır değilse null. */
export function veriYaniti(durum, simdi = Date.now()) {
  const mekke = sehirYaniti(durum?.hava?.mekke, simdi);
  const medine = sehirYaniti(durum?.hava?.medine, simdi);
  if (!mekke || !medine) return null;
  // En eski şehrin zamanı: uygulama 3 saatten eskiyse MET'e doğrudan gider.
  const zaman = Math.min(durum.hava.mekke.kontrol, durum.hava.medine.kontrol);
  const { kontrol, ...kur } = durum.kur ?? {};
  return {
    guncellendi: new Date(zaman).toISOString(),
    hava: { mekke, medine },
    kur: durum.kur ? kur : null,
  };
}

/** MET'ten şehir durumu. Değişmediyse (Expires dolmadı) null. Hata fırlatır. */
async function metCek(ad, onceki, simdi) {
  if (onceki?.seri?.length && onceki.expires && simdi < onceki.expires) return null;
  const [enlem, boylam] = SEHIRLER[ad];
  const headers = { 'user-agent': USER_AGENT };
  if (onceki?.seri?.length && onceki.lastModified) headers['if-modified-since'] = onceki.lastModified;
  const r = await fetch(`${MET_URL}?lat=${enlem}&lon=${boylam}`, { headers });
  const expires = Date.parse(r.headers.get('expires') ?? '') || null;
  let sehir;
  if (r.status === 304 && onceki?.seri?.length) {
    sehir = { ...onceki, expires, kontrol: simdi };
  } else {
    // 203: ürün sürümü kalkacak uyarısı; veri yine geçerli.
    if (r.status !== 200 && r.status !== 203) throw new Error(`met ${r.status}`);
    const seri = seriCikar(await r.json());
    if (!seri.length) throw new Error('met boş');
    sehir = { seri, bugun: onceki?.bugun, lastModified: r.headers.get('last-modified'), expires, kontrol: simdi };
  }
  sehir.bugun = biriktir(onceki?.bugun, gunlukler(sehir.seri, simdi)[0]);
  return sehir;
}

/** {TRY: .., SAR: ..}; eksik ya da sıfır kur varsa hata. */
export function kurSec(rates, anahtar = (c) => c) {
  return Object.fromEntries(KUR_KODLARI.map((c) => {
    const v = rates?.[anahtar(c)];
    if (typeof v !== 'number' || !(v > 0)) throw new Error(`kur yok: ${c}`);
    return [c, v];
  }));
}

async function kurCek(simdi) {
  const al = async (url) => {
    const r = await fetch(url, { headers: { 'user-agent': USER_AGENT } });
    if (!r.ok) throw new Error(`kur ${r.status}`);
    return r.json();
  };
  const kur = (kaynak, oranlar, zaman) =>
    ({ taban: 'USD', oranlar, kaynak, guncellendi: new Date(zaman || simdi).toISOString(), kontrol: simdi });
  try {
    const j = await al('https://open.er-api.com/v6/latest/USD');
    return kur('ExchangeRate-API', kurSec(j.rates), (j.time_last_update_unix ?? 0) * 1000);
  } catch (e) {
    console.error('kur er-api', e.message);
  }
  let j;
  try {
    j = await al('https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.json');
  } catch {
    j = await al('https://latest.currency-api.pages.dev/v1/currencies/usd.json');
  }
  return kur('fawazahmed0', kurSec(j.usd, (c) => c.toLowerCase()), Date.parse(j.date));
}

/** Cron işi. Bir kaynak hata verirse eskisi kalır; değişiklik yoksa KV'ye yazılmaz. */
export async function veriGuncelle(env, simdi = Date.now()) {
  const durum = (await env.VERI.get(KV_KEY, 'json')) ?? { hava: {} };
  let degisti = false;
  for (const ad of Object.keys(SEHIRLER)) {
    try {
      const yeni = await metCek(ad, durum.hava[ad], simdi);
      if (yeni) {
        durum.hava[ad] = yeni;
        degisti = true;
      }
    } catch (e) {
      console.error('veri hava', ad, e.message);
    }
  }
  if (!durum.kur || simdi - durum.kur.kontrol >= KUR_ARALIGI_MS) {
    try {
      durum.kur = await kurCek(simdi);
      degisti = true;
    } catch (e) {
      console.error('veri kur', e.message);
    }
  }
  if (degisti) await env.VERI.put(KV_KEY, JSON.stringify(durum));
}

export async function handleVeri(env) {
  const govde = veriYaniti(await env.VERI.get(KV_KEY, 'json'));
  return new Response(JSON.stringify(govde ?? { error: 'not_ready' }), {
    status: govde ? 200 : 503,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': govde ? 'public, max-age=900' : 'no-store',
    },
  });
}
