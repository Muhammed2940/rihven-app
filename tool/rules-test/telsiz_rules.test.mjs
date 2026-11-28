// Telsiz söz isteme kuralları: telsiz/{id}.speaker_uid ve telsiz/{id}/talk_requests/{uid}.
// Yerel öykünücü; gerçek veritabanına dokunmaz.
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, serverTimestamp } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-telsiz',
  firestore: { rules: readFileSync('../../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8089 },
});
await env.clearFirestore();

const A = 'ag_A', B = 'ag_B';
const BID = `${A}_trip1`;
const OFF = `${A}_trip2`;

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  const u = (id, d) => setDoc(doc(db, 'users', id), { user_name: id, ...d });
  await u('g1', { user_type: 'misafir', agency_id: A });
  await u('g2', { user_type: 'misafir', agency_id: A });
  await u('gB', { user_type: 'misafir', agency_id: B });
  await u('a1', { user_type: 'acente_admin', agency_id: A });
  await u('aB', { user_type: 'acente_admin', agency_id: B });
  const b = (id, live) => setDoc(doc(db, 'telsiz', id), {
    agency_id: A, trip_id: id.split('_').pop(), room: `telsiz_${id}`, guide_id: 'a1', guide_name: 'Rehber',
    live, speaker_uid: '', speaker_name: '',
  });
  await b(BID, true);
  await b(OFF, false);
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.test` }).firestore();
let pass = 0, fail = 0;
async function t(name, fn) {
  try { await fn(); pass++; console.log('  OK  ', name); }
  catch (e) { fail++; console.log('  HATA', name, '→', e.message.split('\n')[0]); }
}
const req = (db, bid, uid) => doc(db, 'telsiz', bid, 'talk_requests', uid);
const body = (uid, over = {}) => ({ uid, name: 'Ayşe', requested_at: serverTimestamp(), ...over });

// --- İstek oluşturma -------------------------------------------------------
await t('misafir kendi adına söz ister', () => assertSucceeds(setDoc(req(as('g1'), BID, 'g1'), body('g1'))));
await t('misafir başkası adına isteyemez', () => assertFails(setDoc(req(as('g1'), BID, 'g2'), body('g2'))));
await t('uid alanı belge id\'sinden farklı OLMAZ', () => assertFails(setDoc(req(as('g2'), BID, 'g2'), body('g1'))));
await t('fazladan alan OLMAZ', () => assertFails(setDoc(req(as('g2'), BID, 'g2'), body('g2', { x: 1 }))));
await t('uzun ad OLMAZ', () => assertFails(setDoc(req(as('g2'), BID, 'g2'), body('g2', { name: 'a'.repeat(81) }))));
await t('sahte zaman OLMAZ', () => assertFails(setDoc(req(as('g2'), BID, 'g2'), body('g2', { requested_at: new Date(0) }))));
await t('başka acente misafiri isteyemez', () => assertFails(setDoc(req(as('gB'), BID, 'gB'), body('gB'))));
await t('yayın kapalıyken istenemez', () => assertFails(setDoc(req(as('g2'), OFF, 'g2'), body('g2'))));

// --- Okuma ------------------------------------------------------------------
await t('misafir kendi isteğini okur', () => assertSucceeds(getDoc(req(as('g1'), BID, 'g1'))));
await t('misafir başkasının isteğini okuyamaz', () => assertFails(getDoc(req(as('g2'), BID, 'g1'))));
await t('misafir istek listesini okuyamaz', () => assertFails(getDocs(collection(as('g1'), 'telsiz', BID, 'talk_requests'))));
await t('rehber istek listesini okur', () => assertSucceeds(getDocs(collection(as('a1'), 'telsiz', BID, 'talk_requests'))));
await t('başka acente rehberi listeyi okuyamaz', () => assertFails(getDocs(collection(as('aB'), 'telsiz', BID, 'talk_requests'))));

// --- Söz verme / bırakma ----------------------------------------------------
const bdoc = (db) => doc(db, 'telsiz', BID);
await t('misafir kendine söz veremez', () => assertFails(updateDoc(bdoc(as('g1')), { speaker_uid: 'g1', speaker_name: 'Ayşe' })));
await t('rehber söz verir', () => assertSucceeds(updateDoc(bdoc(as('a1')), { speaker_uid: 'g1', speaker_name: 'Ayşe' })));
await t('rehber isteği siler', () => assertSucceeds(deleteDoc(req(as('a1'), BID, 'g1'))));
await t('başka misafir sözü kaldıramaz', () => assertFails(updateDoc(bdoc(as('g2')), { speaker_uid: '', speaker_name: '' })));
await t('söz verilen misafir sözü başkasına devredemez', () => assertFails(updateDoc(bdoc(as('g1')), { speaker_uid: 'g2', speaker_name: 'X' })));
await t('söz verilen misafir başka alan değiştiremez', () => assertFails(updateDoc(bdoc(as('g1')), { speaker_uid: '', speaker_name: '', live: false })));
await t('söz verilen misafir sözü bırakır', () => assertSucceeds(updateDoc(bdoc(as('g1')), { speaker_uid: '', speaker_name: '' })));
await t('bıraktıktan sonra misafir yazamaz', () => assertFails(updateDoc(bdoc(as('g1')), { speaker_uid: '', speaker_name: '' })));

// --- Silme ------------------------------------------------------------------
await t('misafir yeniden ister', () => assertSucceeds(setDoc(req(as('g2'), BID, 'g2'), body('g2'))));
await t('başka misafir isteği silemez', () => assertFails(deleteDoc(req(as('g1'), BID, 'g2'))));
await t('başka acente rehberi isteği silemez', () => assertFails(deleteDoc(req(as('aB'), BID, 'g2'))));
await t('misafir kendi isteğini geri çeker', () => assertSucceeds(deleteDoc(req(as('g2'), BID, 'g2'))));

console.log(`\ntelsiz: ${pass} geçti, ${fail} hata`);
await env.cleanup();
process.exit(fail ? 1 : 0);
