#!/usr/bin/env node
/**
 * Rehber rolüne geçiş (tool/REHBER_SEMA.md "Geçiş"). Admin SDK / servis hesabı YOK; REST + süper admin oturumu.
 *
 * Bugün rehber olarak kullanılan acente_admin hesapları OTOMATİK değişmez. Varsayılan KURU çalıştırma:
 * acente_admin ve rehber hesaplarını, sefer atamalarını (trip_managers) ve yapılacak işleri listeler, hiçbir şey yazmaz.
 *
 *   UMRE_SA_ID=SP294054 UMRE_SA_SIFRE=... node tool/rehber_gecis.js
 *   UMRE_SA_ID=SP294054 UMRE_SA_SIFRE=... node tool/rehber_gecis.js --uygula --uid <uid>
 *
 * --uygula --uid <uid> (tek hesap):
 *   1. users/{uid}.user_type = 'rehber' (agency_id boş olamaz; yalnız acente_admin ya da zaten rehber olan hesap)
 *   2. RTDB roles/{uid} = { role: 'rehber', agencyId }
 *   3. trip_managers: rastgele kimlikli belgeler sabit kimliğe ({tripId}_{uid}) taşınır (önce yeni yazılır, sonra eski silinir)
 *   4. RTDB guide_assignments/{uid}/{hacıUid} = true: atandığı seferlerdeki (mekke/medine_seferi_id) ve rehber_uid'i
 *      bu hesap olan aynı acentedeki hacılar (yalnız user_type misafir).
 * Tekrar çalıştırılabilir (idempotent).
 */
"use strict";
const K = require("./_kimlik_ortak");

const RTDB = "https://umrerehberim-cc99e-default-rtdb.firebaseio.com";
const arg = (n) => {
  const i = process.argv.indexOf(n);
  return i >= 0 ? process.argv[i + 1] : undefined;
};
const UYGULA = process.argv.includes("--uygula");

async function rtdb(method, p, body, tok) {
  const r = await fetch(`${RTDB}/${p}.json?auth=${encodeURIComponent(tok)}`, {
    method, headers: { "Content-Type": "application/json" }, body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await r.text();
  if (!r.ok) throw new Error(`RTDB ${method} ${p}: ${r.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

const eq = (field, value) => ({ fieldFilter: { field: { fieldPath: field }, op: "EQUAL", value: K.toValue(value) } });
const and = (...f) => (f.length === 1 ? f[0] : { compositeFilter: { op: "AND", filters: f } });
const sorgu = (col, ...f) => ({ from: [{ collectionId: col }], where: and(...f) });

async function rehberDurumu(u, tok) {
  const uid = u.id, ag = u.data.agency_id || "";
  const tms = await K.runQuery(sorgu("trip_managers", eq("user_id", uid)), tok);
  const tripIds = [...new Set(tms.map((t) => t.data.trip_id).filter(Boolean))];
  const haci = new Map();
  if (ag) {
    for (const tripId of tripIds) {
      for (const alan of ["mekke_seferi_id", "medine_seferi_id"]) {
        for (const h of await K.runQuery(sorgu("users", eq("agency_id", ag), eq(alan, tripId)), tok)) {
          if (h.data.user_type === "misafir") haci.set(h.id, h.data.user_name || "");
        }
      }
    }
    for (const h of await K.runQuery(sorgu("users", eq("agency_id", ag), eq("rehber_uid", uid)), tok)) {
      if (h.data.user_type === "misafir") haci.set(h.id, h.data.user_name || "");
    }
  }
  haci.delete(uid);
  const tasinacak = tms.filter((t) => t.id !== `${t.data.trip_id}_${uid}`);
  const yabanci = tms.filter((t) => (t.data.agency_id || "") !== ag);
  return { uid, ag, tms, tripIds, haci, tasinacak, yabanci };
}

async function main() {
  const id = process.env.UMRE_SA_ID, pw = process.env.UMRE_SA_SIFRE;
  if (!id || !pw) throw new Error("UMRE_SA_ID ve UMRE_SA_SIFRE ortam değişkenleri gerekli (süper admin Kullanıcı ID + şifre).");
  const sa = await K.signInWithPassword(K.loginIdToEmail(id), pw);
  if (!sa.ok) throw new Error(`Süper admin girişi başarısız: ${sa.error}`);
  const tok = sa.idToken;

  if (!UYGULA) {
    console.log("KURU ÇALIŞTIRMA (hiçbir şey yazılmaz). Tek hesabı çevirmek için: --uygula --uid <uid>\n");
    for (const tip of ["acente_admin", "rehber"]) {
      const list = await K.runQuery(sorgu("users", eq("user_type", tip)), tok);
      console.log(`== ${tip} (${list.length})`);
      for (const u of list) {
        const d = await rehberDurumu(u, tok);
        console.log(`- ${u.data.user_name || "(adsız)"}  ID ${u.data.login_id || "-"}  uid ${u.id}  acente ${d.ag || "(yok)"}`);
        console.log(`    sefer atamaları: ${d.tms.length} (sabit kimliğe taşınacak ${d.tasinacak.length}, başka acente ${d.yabanci.length})`
          + `  seferler: ${d.tripIds.join(", ") || "-"}`);
        console.log(`    guide_assignments'a yazılacak hacı: ${d.haci.size}${d.haci.size ? "  (" + [...d.haci.values()].slice(0, 5).join(", ") + (d.haci.size > 5 ? ", …" : "") + ")" : ""}`);
        if (!d.ag) console.log("    UYARI: acentesi yok, rehbere çevrilemez.");
      }
      console.log("");
    }
    return;
  }

  const uid = arg("--uid");
  if (!uid) throw new Error("--uygula ile --uid <uid> gerekli (tek hesap).");
  const u = await K.getDocument("users", uid, tok);
  if (!u) throw new Error(`users/${uid} yok`);
  if (!["acente_admin", "rehber"].includes(u.data.user_type)) throw new Error(`Yalnız acente_admin çevrilir (bu hesap: ${u.data.user_type})`);
  if (!u.data.agency_id) throw new Error("Acentesi olmayan hesap rehber olamaz.");
  const d = await rehberDurumu(u, tok);

  // 1) users.user_type
  if (u.data.user_type !== "rehber") {
    await K.commit([{
      update: { name: K.docName("users", uid), fields: K.toFields({ user_type: "rehber", updated_at: new Date() }) },
      updateMask: { fieldPaths: ["user_type", "updated_at"] },
      currentDocument: { exists: true },
    }], tok);
  }
  console.log(`users/${uid}.user_type = rehber`);
  // 2) roles
  await rtdb("PUT", `roles/${uid}`, { role: "rehber", agencyId: d.ag }, tok);
  console.log(`roles/${uid} = { role: rehber, agencyId: ${d.ag} }`);
  // 3) trip_managers sabit kimlik (yalnız kendi acentesinin belgeleri)
  for (const t of d.tasinacak) {
    if ((t.data.agency_id || "") !== d.ag) { console.log(`  atlandı (başka acente): trip_managers/${t.id}`); continue; }
    const yeni = `${t.data.trip_id}_${uid}`;
    if (!(await K.getDocument("trip_managers", yeni, tok))) {
      await K.commit([{
        update: { name: K.docName("trip_managers", yeni), fields: K.toFields({ id: yeni, trip_id: t.data.trip_id, user_id: uid, agency_id: d.ag, created_at: new Date() }) },
        currentDocument: { exists: false },
      }], tok);
    }
    await K.commit([{ delete: K.docName("trip_managers", t.id) }], tok);
    console.log(`  trip_managers/${t.id} → ${yeni}`);
  }
  // 4) guide_assignments
  if (d.haci.size) {
    const patch = {};
    for (const h of d.haci.keys()) patch[h] = true;
    await rtdb("PATCH", `guide_assignments/${uid}`, patch, tok);
  }
  console.log(`guide_assignments/${uid}: ${d.haci.size} hacı`);
  console.log("Tamam. Kullanıcı uygulamadan çıkış yapıp yeniden girmeli.");
}

main().catch((e) => { console.error("HATA:", e.message); process.exit(1); });
