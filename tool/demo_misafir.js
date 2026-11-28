#!/usr/bin/env node
/**
 * Test için acente misafiri açar (Kullanıcı ID + basit şifre). Telsiz, takvim gibi acente
 * özellikleri yalnız acente hesabında çalışır (Google/Apple hesabı acenteye bağlanamaz).
 * Şablon: mevcut demo misafir (aynı acente, sefer, otel, oda). `demo_seed: true` ile işaretlenir.
 *
 *   UMRE_SA_ID=SP294054 UMRE_SA_SIFRE=... node tool/demo_misafir.js --ad "Emir Mert" --id 4040404 --sifre umre2026 [--email x@gmail.com] [--rol rehber]
 *   ... node tool/demo_misafir.js --sil 4040404
 */
const K = require("./_kimlik_ortak");

const RTDB = "https://umrerehberim-cc99e-default-rtdb.firebaseio.com";
const SABLONLAR = {
  misafir: "1FTr7aj5DQSr5uZaQt66FbEVb2B3", // Ayşe Demir (demo misafir, Hekzapot)
  rehber: "xCGk6nMnKeZoXwOA97hM2VcvzkT2", // Ahmet Yılmaz (demo acente admini, Hekzapot)
};
const arg = (n) => {
  const i = process.argv.indexOf(n);
  return i >= 0 ? process.argv[i + 1] : undefined;
};

async function rtdb(method, p, body, tok) {
  const r = await fetch(`${RTDB}/${p}.json?auth=${encodeURIComponent(tok)}`, {
    method, headers: { "Content-Type": "application/json" }, body: body === undefined ? undefined : JSON.stringify(body),
  });
  if (!r.ok) throw new Error(`RTDB ${method} ${p}: ${r.status} ${await r.text()}`);
}

async function main() {
  const sa = await K.signInWithPassword(K.loginIdToEmail(process.env.UMRE_SA_ID), process.env.UMRE_SA_SIFRE);
  const tok = sa.idToken;

  const silId = arg("--sil");
  if (silId) {
    const li = await K.getDocument("login_ids", silId, tok);
    if (!li) throw new Error(`${silId} yok`);
    const uid = li.data.uid;
    await K.commit([{ delete: K.docName("users", uid) }, { delete: K.docName("login_ids", silId) }], tok);
    await rtdb("DELETE", `roles/${uid}`, undefined, tok);
    console.log(`${silId} silindi (users, login_ids, roles). Auth hesabı Firebase konsolundan silinebilir: ${uid}`);
    return;
  }

  const ad = arg("--ad"), loginId = arg("--id"), sifre = arg("--sifre"), email = arg("--email") || "";
  if (!ad || !loginId || !sifre) throw new Error("--ad, --id ve --sifre gerekli");
  if (!/^[A-Z0-9]{6,10}$/i.test(loginId)) throw new Error("ID 6-10 harf/rakam olmalı");
  if (sifre.length < 6) throw new Error("şifre en az 6 karakter (Firebase)");
  const mevcut = await K.getDocument("login_ids", loginId.toUpperCase(), tok);
  if (mevcut && await K.getDocument("users", mevcut.data.uid, tok)) throw new Error(`${loginId} kullanımda, başka ID seçin`);

  const rol = arg("--rol") || "misafir";
  if (!SABLONLAR[rol]) throw new Error("--rol misafir | rehber");
  const sablon = await K.getDocument("users", SABLONLAR[rol], tok);
  if (!sablon) throw new Error("şablon misafir bulunamadı");

  let r = await K.signUp(K.loginIdToEmail(loginId), sifre);
  if (!r.ok && String(r.error).startsWith("EMAIL_EXISTS")) {
    // Önceki yarım deneme: aynı şifreyle girip uid'i al, kaldığı yerden sürdür.
    const g = await K.signInWithPassword(K.loginIdToEmail(loginId), sifre);
    r = { ok: true, uid: g.localId || g.uid };
  }
  if (!r.ok || !r.uid) throw new Error(`signUp: ${r.error}`);
  const uid = r.uid;
  const now = new Date();
  const d = { ...sablon.data };
  // auth_migrated / disabled: kural yazdırmaz; login_id, login_ids kaydı ÖNCE yazılınca eklenir.
  for (const k of ["fcm_token", "user_tc", "phone", "created_at", "updated_at", "kvkk_accepted_at",
    "auth_migrated", "disabled", "user_location", "last_active_at"]) delete d[k];
  Object.assign(d, { user_name: ad, login_id: loginId.toUpperCase(), email, demo_seed: true });
  const fields = K.toFields(d);
  for (const k of ["created_at", "updated_at"]) fields[k] = { timestampValue: now.toISOString() };
  if (!(await K.getDocument("login_ids", loginId.toUpperCase(), tok))) {
    await K.commit([K.loginIdCreateWrite(loginId.toUpperCase(), uid)], tok);
  }
  await K.commit([{ update: { name: K.docName("users", uid), fields }, currentDocument: { exists: false } }], tok);
  await rtdb("PUT", `roles/${uid}`, { role: d.user_type, agencyId: d.agency_id }, tok);
  console.log(`Açıldı (${d.user_type}): ${ad}  Kullanıcı ID ${loginId.toUpperCase()}  şifre ${sifre}  (acente ${d.agency_id})`);
}

main().catch((e) => { console.error("HATA:", e.message); process.exit(1); });
