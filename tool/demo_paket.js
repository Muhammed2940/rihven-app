#!/usr/bin/env node
/**
 * Demo paket hakkı: bireysel (Google/Apple) kullanıcıya Umre / Aile / Full paketi tanımlar
 * ya da siler. Test içindir; mağaza satın alması olmadan `entitlements/{uid}` yazar.
 * Süper admin hesabıyla REST üzerinden çalışır (kurallar süper admine izin verir).
 *
 * Kullanım (proje kökünde):
 *   UMRE_SA_ID=SP294054 UMRE_SA_SIFRE=... node tool/demo_paket.js --listele
 *   ... node tool/demo_paket.js --email ornek@gmail.com --paket aile
 *   ... node tool/demo_paket.js --email ornek@gmail.com --paket full     (onaylı, tarih + otel dolu)
 *   ... node tool/demo_paket.js --email ornek@gmail.com --sil
 *
 * Hesabın önce uygulamada "Google ile devam et" → Kayıt Tamamla ile açılmış olması gerekir.
 * Demo hakları `source: 'demo'` ile yazılır; `--temizle` hepsini siler.
 */
const K = require("./_kimlik_ortak");

const arg = (n) => {
  const i = process.argv.indexOf(n);
  return i >= 0 ? process.argv[i + 1] : undefined;
};
const has = (n) => process.argv.includes(n);
const DAY = 86400000;
const ts = (ms) => new Date(ms).toISOString();

async function superToken() {
  const id = process.env.UMRE_SA_ID;
  const pw = process.env.UMRE_SA_SIFRE;
  if (!id || !pw) throw new Error("UMRE_SA_ID ve UMRE_SA_SIFRE ortam değişkenleri gerekli (süper admin Kullanıcı ID + şifre).");
  const r = await K.signInWithPassword(K.loginIdToEmail(id), pw);
  return r.idToken;
}

async function bireyseller(tok) {
  return K.runQuery({
    from: [{ collectionId: "users" }],
    where: { fieldFilter: { field: { fieldPath: "account_kind" }, op: "EQUAL", value: { stringValue: "bireysel" } } },
    limit: 200,
  }, tok);
}

async function main() {
  const tok = await superToken();

  if (has("--listele")) {
    const list = await bireyseller(tok);
    if (!list.length) console.log("Bireysel kullanıcı yok (önce uygulamada Google ile kaydolun).");
    for (const u of list) {
      const e = await K.getDocument("entitlements", u.id, tok);
      const p = e ? `${e.data.paket}/${e.data.status} → ${String(e.data.paid_until).slice(0, 10)} (${e.data.source})` : "ücretsiz";
      console.log(`${u.data.email}  ${u.data.user_name}  [${u.data.auth_provider}]  ${p}`);
    }
    return;
  }

  if (has("--temizle")) {
    const list = await bireyseller(tok);
    const writes = [];
    for (const u of list) {
      const e = await K.getDocument("entitlements", u.id, tok);
      if (e && e.data.source === "demo") writes.push({ delete: K.docName("entitlements", u.id) });
    }
    if (writes.length) await K.commit(writes, tok);
    console.log(`${writes.length} demo hak silindi.`);
    return;
  }

  const email = (arg("--email") || "").trim().toLowerCase();
  if (!email) throw new Error("--email gerekli (ya da --listele / --temizle).");
  const list = await bireyseller(tok);
  const u = list.find((x) => String(x.data.email || "").toLowerCase() === email);
  if (!u) throw new Error(`${email} bulunamadı. Önce uygulamada bu hesapla "Google ile devam et" → Kayıt Tamamla.`);

  if (has("--sil")) {
    await K.commit([{ delete: K.docName("entitlements", u.id) }], tok);
    console.log(`${email}: paket silindi (ücretsiz).`);
    return;
  }

  const paket = arg("--paket");
  if (!["umre", "aile", "full"].includes(paket)) throw new Error("--paket umre | aile | full");
  const now = Date.now();
  const data = {
    paket, status: "active", paid_until: { __ts: ts(now + 30 * DAY) }, source: "demo",
  };
  if (paket === "full") {
    // Onaylı Full: tarihleri ve oteli yönetici girer; kullanıcı ekranında Kutsal Yolculuk kartları dolu görünür.
    Object.assign(data, {
      mekke_start: { __ts: ts(now + 5 * DAY) }, mekke_end: { __ts: ts(now + 10 * DAY) },
      mekke_hotel: "Swissotel Al Maqam",
      medine_start: { __ts: ts(now + 10 * DAY) }, medine_end: { __ts: ts(now + 15 * DAY) },
      medine_hotel: "Pullman Zamzam Madinah",
    });
  }
  const fields = {};
  for (const [k, v] of Object.entries(data)) {
    fields[k] = v && v.__ts ? { timestampValue: v.__ts } : K.toValue(v);
  }
  await K.commit([{
    update: { name: K.docName("entitlements", u.id), fields },
    updateTransforms: [{ fieldPath: "updated_at", setToServerValue: "REQUEST_TIME" }],
  }], tok);
  console.log(`${email}: ${paket} paketi tanımlandı (30 gün${paket === "full" ? ", onaylı, tarih+otel dolu" : ""}).`);
}

main().catch((e) => {
  console.error("HATA:", e.message);
  process.exit(1);
});
