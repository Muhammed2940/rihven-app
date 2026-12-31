# Kural testlerini (telsiz, aile takibi, esnaf, kontrol merkezi, hatim, kimlik alanlarÄ±, bireysel, paket) yerel Firestore Ã¶ykÃ¼nÃ¼cÃ¼sÃ¼nde Ã§alÄ±ÅŸtÄ±rÄ±r (gerÃ§ek veritabanÄ±na dokunmaz).
# Ã–ykÃ¼nÃ¼cÃ¼ Java 11+ ister; Android Studio'nun getirdiÄŸi JBR kullanÄ±lÄ±r.
Set-Location $PSScriptRoot
Copy-Item -Path (Join-Path $PSScriptRoot '..\..\firestore.rules') -Destination (Join-Path $PSScriptRoot 'firestore.rules') -Force
Copy-Item -Path (Join-Path $PSScriptRoot '..\..\database.rules.json') -Destination (Join-Path $PSScriptRoot 'database.rules.json') -Force
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:Path = "$env:JAVA_HOME\bin;$env:APPDATA\npm;$env:Path"
& (Join-Path $PSScriptRoot 'node_modules\.bin\firebase.cmd') emulators:exec --only firestore,database --project demo-esnaf "node esnaf_rules.test.mjs && node cc_rules.test.mjs && node hatim_rules.test.mjs && node auth_rules.test.mjs && node bireysel_rules.test.mjs && node paket_rules.test.mjs && node aile_takibi_rules.test.mjs && node tracking_public_rules.test.mjs && node telsiz_rules.test.mjs && node reports_rules.test.mjs && node agency_link_rules.test.mjs && node yonetim_rules.test.mjs && node sos_rules.test.mjs && node rehber_rules.test.mjs && node acente_girisleri_rules.test.mjs && node web_panel_rules.test.mjs && node arkadas_rules.test.mjs && node sos_relay_rules.test.mjs && node mesaj_rules.test.mjs && node arkadas_mesaj_rules.test.mjs && node genel_bildirim_rules.test.mjs && node konaklama_rules.test.mjs"
