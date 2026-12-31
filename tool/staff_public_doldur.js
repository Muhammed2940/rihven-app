/**
 * Bir kerelik doldurma: mevcut personelin (acente_admin, rehber, yonetici; acentesi olan) açık kartını
 * staff_public/{uid} = {user_name, user_tel, agency_id, updated_at} olarak yazar. Misafir rehber
 * adı/telefonunu buradan okur. Yeni firestore.rules yüklendikten SONRA çalıştırın.
 *
 *   node tool/staff_public_doldur.js          (yalnız listeler)
 *   node tool/staff_public_doldur.js --yaz    (yazar)
 *
 * Kök süper admin şifresi: UMRE_KOK_SIFRE ortam değişkeni, yoksa sorulur.
 */
const K = require("./_kimlik_ortak");

const TIPLER = ["acente_admin", "rehber", "yonetici"];

async function main() {
  const yaz = process.argv.includes("--yaz");
  const root = await K.signInWithPassword(K.tcToEmail(K.ROOT_TC), await K.rootPassword());
  if (!root.ok) throw new Error(`Kök girişi başarısız (${root.error}).`);
  const tok = root.idToken;

  const users = await K.listDocuments("users", tok);
  const writes = [];
  for (const u of users) {
    const d = u.data;
    if (!TIPLER.includes(d.user_type) || !d.agency_id) continue;
    console.log(`  ${d.user_type.padEnd(13)} ${u.id}`);
    writes.push({
      update: {
        name: K.docName("staff_public", u.id),
        fields: K.toFields({ user_name: d.user_name || "", user_tel: d.user_tel || "", agency_id: d.agency_id }),
      },
      // Kural updated_at == request.time ister.
      updateTransforms: [{ fieldPath: "updated_at", setToServerValue: "REQUEST_TIME" }],
    });
  }
  console.log(`${writes.length} personel.`);
  if (!yaz) return console.log("Yazmak için: node tool/staff_public_doldur.js --yaz");
  // Kural her belge için users/{uid} okur; istek başına okuma sınırı için küçük gruplar.
  for (let i = 0; i < writes.length; i += 5) await K.commit(writes.slice(i, i + 5), tok);
  console.log("Yazıldı.");
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
