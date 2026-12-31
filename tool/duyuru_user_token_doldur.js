/**
 * Bir kerelik doldurma: `user_token` alanı HİÇ olmayan eski duyurulara (notifications) `user_token: null`
 * yazar. Misafir genel duyuruları `where user_token == null` ile okur; alanı olmayan belge bu sorguya
 * düşmez. Yeni firestore.rules yüklenmeden ÖNCE çalıştırın.
 *
 *   node tool/duyuru_user_token_doldur.js --dry-run   (yalnız sayar; bayraksız da böyle)
 *   node tool/duyuru_user_token_doldur.js --yaz       (yazar)
 *
 * Kök süper admin şifresi: UMRE_KOK_SIFRE ortam değişkeni, yoksa sorulur.
 */
const K = require("./_kimlik_ortak");

async function main() {
  const yaz = process.argv.includes("--yaz") && !process.argv.includes("--dry-run");
  const root = await K.signInWithPassword(K.tcToEmail(K.ROOT_TC), await K.rootPassword());
  if (!root.ok) throw new Error(`Kök girişi başarısız (${root.error}).`);
  const tok = root.idToken;

  const hepsi = await K.listDocuments("notifications", tok);
  const eksik = hepsi.filter((d) => !("user_token" in d.data));
  console.log(`${hepsi.length} duyuru, user_token alanı olmayan: ${eksik.length}`);
  if (!yaz) return console.log("Yazmak için: node tool/duyuru_user_token_doldur.js --yaz");
  const writes = eksik.map((d) => ({
    // updateMask: yalnız bu alan yazılır, belgenin kalanı değişmez.
    update: { name: K.docName("notifications", d.id), fields: K.toFields({ user_token: null }) },
    updateMask: { fieldPaths: ["user_token"] },
    currentDocument: { exists: true },
  }));
  // İstek başına kural okuma sınırı için küçük gruplar.
  for (let i = 0; i < writes.length; i += 10) await K.commit(writes.slice(i, i + 10), tok);
  console.log("Yazıldı.");
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
