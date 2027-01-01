// Worker kimlik doğrulaması ve PostgreSQL geçişi (ARKA_UC) yardımcıları.
//
// ARKA_UC (wrangler.toml [vars]):
//   'firebase' (varsayılan): bugünkü davranış; Firebase ID token.
//   'api': veri Firebase'den kendi sunucumuza (umre-api, PHP + PostgreSQL) taşındı. Firebase'e dokunan uçlar
//          (TASINAN) 410 {error: 'moved', to} döner: uygulamanın API kipi zaten sunucuya gider; eski sürüm
//          uygulamalar sessizce düşer (hepsi "en iyi çaba" uçlarıydı). Worker'da yalnız Firebase'siz işler kalır:
//          GET /veri (hava + kur) ve POST /ceviri (Workers AI).
//
// umre-api erişim jetonu (ES256, iss=umre-api, aud=rihven-app; sözleşme §5) UMRE_API_JWKS ile doğrulanır:
// sunucunun GENEL anahtar(lar)ı JWK kümesi olarak ({"keys":[{kty:"EC",crv:"P-256",x,y,kid,alg:"ES256"}]}).
// Genel anahtar gizli değildir ([vars]'a yazılabilir); özel anahtar yalnız sunucuda kalır.
// Not: imza doğrulaması jetonun iptalini (token_revoked) bilmez; /ceviri için kabul edilebilir (ömür 15 dk).
import { createLocalJWKSet, decodeProtectedHeader, jwtVerify } from 'jose';

/** Worker ucu → sunucudaki karşılığı (API_SOZLESME.md). */
export const TASINAN = {
  '/token': 'POST /v1/telsiz/token',
  '/purchase': 'POST /v1/purchases/verify',
  '/push/genel': 'POST /v1/genel-bildirimler (push_outbox)',
  '/push/sos': 'POST /v1/sos (push_outbox)',
  '/push/duyuru': 'POST /v1/notifications (push_outbox)',
  '/account/delete': 'DELETE /v1/users/{id}',
};

export const apiModu = (env) => env?.ARKA_UC === 'api';

let jwksOnbellek = { ham: null, kume: null };
function apiJwks(env) {
  const ham = env?.UMRE_API_JWKS;
  if (!ham) return null;
  if (jwksOnbellek.ham !== ham) {
    const kume = typeof ham === 'string' ? JSON.parse(ham) : ham;
    jwksOnbellek = { ham, kume: createLocalJWKSet(kume) };
  }
  return jwksOnbellek.kume;
}

/**
 * Bearer jetonu doğrular. Dönüş: {uid, claims, kaynak: 'firebase'|'api'} ya da null (geçersiz).
 * - ES256 başlıklı jeton → umre-api (UMRE_API_JWKS tanımlıysa).
 * - Diğerleri → Firebase (ARKA_UC 'api' iken Firebase jetonu KABUL EDİLMEZ).
 */
export async function kimlikDogrula(idToken, env, firebaseJwks) {
  let alg = '';
  try {
    alg = decodeProtectedHeader(idToken).alg ?? '';
  } catch {
    return null;
  }
  try {
    if (alg === 'ES256') {
      const kume = apiJwks(env);
      if (!kume) return null;
      const { payload } = await jwtVerify(idToken, kume, { issuer: 'umre-api', audience: 'rihven-app', algorithms: ['ES256'] });
      return payload.sub ? { uid: payload.sub, claims: payload, kaynak: 'api' } : null;
    }
    if (apiModu(env)) return null;
    const { payload } = await jwtVerify(idToken, firebaseJwks, {
      issuer: `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}`,
      audience: env.FIREBASE_PROJECT_ID,
    });
    return payload.sub ? { uid: payload.sub, claims: payload, kaynak: 'firebase' } : null;
  } catch {
    return null;
  }
}
