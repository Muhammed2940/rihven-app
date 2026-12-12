#!/usr/bin/env node
/**
 * Demo rehber hesabı (tool/REHBER_SEMA.md). YALNIZ EKLER, hiçbir şey silmez; tekrar çalıştırılabilir.
 *   - Auth hesabı `id<ID>@umrerehberim.app` + login_ids/{ID} + users/{uid} (user_type 'rehber', Hekzapot)
 *   - RTDB roles/{uid} = { role: 'rehber', agencyId }
 *   - trip_managers/{demo_trip_mekke}_{uid} (sabit kimlik) → Mekke seferine atanır
 *   - Bir demo misafire (Mehmet Demir) users.rehber_uid = uid
 *   - RTDB guide_assignments/{uid}/{hacıUid} = true (Mekke seferindeki hacılar + rehber_uid bağlı hacı)
 * Şifre yalnız ilk açılışta üretilir ve tool/demo_rehber_sonuc.local.md'ye yazılır (gizli, git'e girmez).
 *
 *   UMRE_SA_ID=SP294054 UMRE_SA_SIFRE=... node tool/demo_rehber.js
 */
"use strict";
const fs = require("fs");
const path = require("path");
const K = require("./_kimlik_ortak");

const RTDB = "https://umrerehberim-cc99e-default-rtdb.firebaseio.com";
const AGENCY_ID = "demo_agency_hekzapot";
const TRIP_MEKKE = "demo_trip_mekke";
const LOGIN_ID = "7070701";
const AD = "Ömer Faruk Aydın (Rehber)";
const SABLON = "xCGk6nMnKeZoXwOA97hM2VcvzkT2"; // Ahmet Yılmaz (demo acente admini, Hekzapot)
const BAGLI_HACI = "7xGRvmCvlDNW0nPnfGg5kvatiod2"; // Mehmet Demir (demo misafir)
const SONUC = path.join(__dirname, "demo_rehber_sonuc.local.md");

async function rtdb(method, p, body, tok) {
  const r = await fetch(`${RTDB}/${p}.json?auth=${encodeURIComponent(tok)}`, {
    method, headers: { "Content-Type": "application/json" }, body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await r.text();
  if (!r.ok) throw new Error(`RTDB ${method} ${p}: ${r.status} ${text}`);
  return text ? JSON.parse(text) : null;
}
const eq = (field, value) => ({ fieldFilter: { field: { fieldPath: field }, op: "EQUAL", value: K.toValue(value) } });
const sorgu = (col, ...f) => ({ from: [{ collectionId: col }], where: { compositeFilter: { op: "AND", filters: f } } });

async function main() {
  const id = process.env.UMRE_SA_ID, pw = process.env.UMRE_SA_SIFRE;
  if (!id || !pw) throw new Error("UMRE_SA_ID ve UMRE_SA_SIFRE ortam değişkenleri gerekli (süper admin Kullanıcı ID + şifre).");
  const sa = await K.signInWithPassword(K.loginIdToEmail(id), pw);
  if (!sa.ok) throw new Error(`Süper admin girişi başarısız: ${sa.error}`);
  const tok = sa.idToken;

  // 1) Hesap
  let uid;
  const li = await K.getDocument("login_ids", LOGIN_ID, tok);
  if (li) {
    uid = li.data.uid;
    const u = await K.getDocument("users", uid, tok);
    if (u && u.data.user_type !== "rehber") throw new Error(`${LOGIN_ID} başka bir hesapta (${u.data.user_type}); LOGIN_ID'yi değiştirin.`);
    console.log(`Hesap zaten var: ${LOGIN_ID} (uid ${uid}); şifre ${path.basename(SONUC)} dosyasında.`);
    if (!u) throw new Error(`login_ids/${LOGIN_ID} var ama users/${uid} yok; elle bakın.`);
  } else {
    const sifre = K.generatePassword(10);
    const r = await K.signUp(K.loginIdToEmail(LOGIN_ID), sifre);
    if (!r.ok) throw new Error(`signUp: ${r.error}`);
    uid = r.uid;
    fs.writeFileSync(SONUC, `# Demo rehber (GİZLİ, git'e girmez)\n\n| Ad | Tip | Kullanıcı ID | Şifre | uid |\n|---|---|---|---|---|\n`
      + `| ${AD} | rehber | \`${LOGIN_ID}\` | \`${sifre}\` | ${uid} |\n`, "utf8");
    const sablon = await K.getDocument("users", SABLON, tok);
    if (!sablon) throw new Error("şablon acente admini bulunamadı");
    const d = { ...sablon.data };
    for (const k of ["fcm_token", "user_tc", "phone", "created_at", "updated_at", "kvkk_accepted_at", "auth_migrated",
      "disabled", "user_location", "last_active_at", "login_id", "email", "user_token"]) delete d[k];
    Object.assign(d, { user_name: AD, user_type: "rehber", agency_id: AGENCY_ID, login_id: LOGIN_ID, demo_seed: true });
    const fields = K.toFields(d);
    const now = new Date().toISOString();
    for (const k of ["created_at", "updated_at"]) fields[k] = { timestampValue: now };
    await K.commit([K.loginIdCreateWrite(LOGIN_ID, uid)], tok);
    await K.commit([{ update: { name: K.docName("users", uid), fields }, currentDocument: { exists: false } }], tok);
    console.log(`Açıldı: ${AD}  Kullanıcı ID ${LOGIN_ID}  şifre ${sifre}  uid ${uid}`);
  }

  // 2) RTDB rolü
  await rtdb("PUT", `roles/${uid}`, { role: "rehber", agencyId: AGENCY_ID }, tok);

  // 3) Mekke seferine sabit kimlikli atama
  const tmId = `${TRIP_MEKKE}_${uid}`;
  if (!(await K.getDocument("trip_managers", tmId, tok))) {
    await K.commit([{
      update: { name: K.docName("trip_managers", tmId),
        fields: K.toFields({ id: tmId, trip_id: TRIP_MEKKE, user_id: uid, agency_id: AGENCY_ID, created_at: new Date() }) },
      currentDocument: { exists: false },
    }], tok);
  }
  console.log(`trip_managers/${tmId}`);

  // 4) Kişi bazlı bağ: bir demo misafire rehber_uid (yalnız alan ekler/günceller)
  const haci = await K.getDocument("users", BAGLI_HACI, tok);
  if (!haci || haci.data.agency_id !== AGENCY_ID) throw new Error("bağlanacak demo misafir bulunamadı");
  if (haci.data.rehber_uid !== uid) {
    await K.commit([{
      update: { name: K.docName("users", BAGLI_HACI), fields: K.toFields({ rehber_uid: uid }) },
      updateMask: { fieldPaths: ["rehber_uid"] },
      currentDocument: { exists: true },
    }], tok);
  }
  console.log(`users/${BAGLI_HACI} (${haci.data.user_name}).rehber_uid = ${uid}`);

  // 5) guide_assignments: Mekke seferindeki hacılar + rehber_uid bağlı hacı
  const hacilar = new Map([[BAGLI_HACI, haci.data.user_name]]);
  for (const alan of ["mekke_seferi_id", "medine_seferi_id"]) {
    for (const h of await K.runQuery(sorgu("users", eq("agency_id", AGENCY_ID), eq(alan, TRIP_MEKKE)), tok)) {
      if (h.data.user_type === "misafir") hacilar.set(h.id, h.data.user_name);
    }
  }
  const patch = {};
  for (const h of hacilar.keys()) patch[h] = true;
  await rtdb("PATCH", `guide_assignments/${uid}`, patch, tok);
  console.log(`guide_assignments/${uid}: ${[...hacilar.values()].join(", ")}`);
}

main().catch((e) => { console.error("HATA:", e.message); process.exit(1); });
