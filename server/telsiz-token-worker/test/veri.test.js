import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { biriktir, gunlukler, kurSec, seriCikar, USER_AGENT, veriGuncelle, veriYaniti, handleVeri } from '../src/veri.js';

const met = JSON.parse(readFileSync(new URL('./fixtures/met_locationforecast.json', import.meta.url), 'utf8'));
const simdi = Date.parse('2026-12-31T09:30:00Z');

test('MET ayrıştırma uygulamadaki hesapla aynı (test/hava_durumu_test.dart)', () => {
  const g = gunlukler(seriCikar(met), simdi);
  assert.equal(g.length, 3);
  assert.equal(g[0].max, 30.5);
  assert.equal(g[0].min, 21.0);
  assert.equal(g[0].uv, 7.0);
  assert.equal(g[1].max, 29.0);
  assert.equal(g[1].min, 18.0);
  assert.match(g[1].sembol, /rainshowers/);
  assert.match(g[2].sembol, /thunder/);
  assert.equal(g[2].uv, null);
});

test('bugünün değerleri biriktirilir; gün değişince sıfırlanır', () => {
  const sabah = { tarih: '2026-12-31', max: 33, min: 20, uv: 8, sembol: 'clearsky_day', sf: 0 };
  const aksam = { tarih: '2026-12-31', max: 27, min: 24, uv: null, sembol: 'cloudy', sf: 10 };
  assert.deepEqual(biriktir(sabah, aksam), { tarih: '2026-12-31', max: 33, min: 20, uv: 8, sembol: 'clearsky_day', sf: 0 });
  const yarin = { ...aksam, tarih: '2027-01-01' };
  assert.equal(biriktir(sabah, yarin), yarin);
});

test('kur: eksik kod hata', () => {
  assert.deepEqual(kurSec({ TRY: 40, SAR: 3.75, EUR: 0.9, GBP: 0.8, JPY: 1 }), { TRY: 40, SAR: 3.75, EUR: 0.9, GBP: 0.8 });
  assert.throws(() => kurSec({ TRY: 40 }));
});

async function kos(env, an, met304 = false) {
  const istekler = [];
  const orig = globalThis.fetch;
  globalThis.fetch = async (url, opts = {}) => {
    istekler.push({ url: String(url), headers: opts.headers ?? {} });
    if (String(url).includes('met.no')) {
      const headers = { 'last-modified': 'Thu, 31 Dec 2026 09:00:00 GMT', expires: 'Thu, 31 Dec 2026 10:00:00 GMT' };
      return new Response(met304 ? null : JSON.stringify(met), { status: met304 ? 304 : 200, headers });
    }
    return new Response(JSON.stringify({ rates: { TRY: 40, SAR: 3.75, EUR: 0.9, GBP: 0.8 } }), { status: 200 });
  };
  try {
    await veriGuncelle(env, an);
  } finally {
    globalThis.fetch = orig;
  }
  return istekler;
}

function sahteKv() {
  const m = new Map();
  let yazim = 0;
  return {
    VERI: {
      get: async (k) => (m.has(k) ? JSON.parse(m.get(k)) : null),
      put: async (k, v) => { yazim++; m.set(k, v); },
    },
    yazim: () => yazim,
  };
}

test('cron: tek yazım, Expires dolmadan istek yok, sonra If-Modified-Since', async () => {
  const env = sahteKv();
  let i = await kos(env, simdi);
  assert.equal(env.yazim(), 1);
  assert.equal(i.length, 3);
  assert.equal(i[0].headers['user-agent'], USER_AGENT);
  assert.match(i[0].url, /lat=21\.4225&lon=39\.8262/);

  i = await kos(env, simdi + 10 * 60_000); // MET Expires dolmadı, kur taze
  assert.equal(i.length, 0);
  assert.equal(env.yazim(), 1);

  const sonra = Date.parse('2026-12-31T10:30:00Z');
  i = await kos(env, sonra, true);
  assert.equal(i.length, 3);
  assert.equal(i[0].headers['if-modified-since'], 'Thu, 31 Dec 2026 09:00:00 GMT');
  assert.equal(env.yazim(), 2);

  const y = veriYaniti(await env.VERI.get('veri'), sonra);
  assert.equal(y.guncellendi, new Date(sonra).toISOString());
  assert.deepEqual(Object.keys(y.hava.mekke), ['sicaklik', 'nem', 'ruzgar', 'sembol', 'gunler']);
  assert.equal(y.hava.mekke.ruzgar, 18);
  assert.deepEqual(Object.keys(y.hava.medine.gunler[0]).sort(), ['max', 'min', 'sembol', 'tarih', 'uv']);
  assert.equal(y.kur.oranlar.SAR, 3.75);
  assert.equal(y.kur.kontrol, undefined);
});

test('/veri: veri yokken 503', async () => {
  const r = await handleVeri(sahteKv());
  assert.equal(r.status, 503);
});
