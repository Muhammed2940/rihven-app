/// Gezilecek yerlerin kapak fotoğrafları: `assets/images/gezi/<yerId>.webp`.
/// Kaynak: ilgili yerin İngilizce Vikipedi maddesindeki ana görsel (Wikimedia Commons),
/// 800 px'e küçültülüp uygulamaya gömüldü (internetsiz de görünür). Değer, Commons'taki
/// dosya adıdır; ekranda "Fotoğraf: Wikimedia Commons" atfıyla dosya sayfasına bağlanır.
/// Listede olmayan yerlerde ekran gradyanlı ikon kapak gösterir.
const Map<String, String> kGeziGorselDosyalari = {
  'arafat': "Pilgrims_cover_Arafat's_roads,_plains_and_mountain_-_Flickr_-_Al_Jazeera_English.jpg",
  'ayn_i_zubeyde': "Wall_of_Canal_of_Zubaidah_in_Makkah.jpg",
  'baki': "Al-Baqi_Cemetery_2021.jpg",
  'bedir': "Badr_city.jpg",
  'cennetul_mualla': "Jannat_ul_Mualla_Cemetery.jpg",
  'cidde_balad': "Old_Jeddah_(Al_Balad)_architecture_3_Feb_2022.jpg",
  'cirane': "Al_-_Jaranah_Mosque.jpg",
  'ebu_kubeys': "Mount_Abu_Kubais,_Ajyad,_Mecca_24231,_Saudi_Arabia_-_panoramio.jpg",
  'hayber': "Khaybar_-_deserted_houses.jpg",
  'hicaz_demiryolu': "Madinah-station.JPG",
  'hira': "Jabbal_An-Nour_(2024).jpg",
  'kibleteyn': "Masjid_al-Qiblatain.jpg",
  'kisve_fabrikasi': "The_Kabah_in_the_Grand_Mosque_of_Makkah,_Saudi_Arabia_(52501405646).jpg",
  'kuba': "Masjid_Quba_Mosque.jpg",
  'kuran_basim_kompleksi': "King_Fahd_Complex_for_the_Printing_of_the_Holy_Quran_04.jpg",
  'mescid_i_biat': "مسجد_البيعة.jpeg",
  'mescid_i_cin': "Mosque_of_the_Jinn_03.jpg",
  'mescid_i_cuma': "Masjid_Jum'ah.jpg",
  'mescid_i_haram': "Edited_Great_Mosque_of_Mecca1_5-2019-ccsa4.0_(cropped).jpg",
  'mescid_i_icabe': "Masjid_Ijabah_Imam_Khairul_Annas.JPG",
  'mescid_i_nebevi': "Masjid_Nabawi_The_Prophet's_Mosque,_Madina.jpg",
  'mescid_i_nemire': "Masjid_al-Namira.jpg",
  'mevlid': "Site_of_the_birthplace_of_the_Prophet_Muhammad,_Mecca,_Saudi_Arabia.jpg",
  'mina': "Mina_Overview.JPG",
  'muzdelife': "Fajr_in_Muzdalifah.jpg",
  'sevr': "Jabele_thor_-_panoramio.jpg",
  'taif': "الطائف_من_جبل_الهدى1.jpg",
  'tebuk': "Tabuk_Fortress_2022.jpg",
  'tenim': "Masjid_Aisha_(1).jpg",
  'uhud': "Jabal-e-Uhud.jpg",
  'yedi_mescitler': "Sab'u_Masajid.jpg",
};

String? geziGorselAsset(String yerId) =>
    kGeziGorselDosyalari.containsKey(yerId) ? 'assets/images/gezi/$yerId.webp' : null;

String commonsSayfasi(String dosya) => 'https://commons.wikimedia.org/wiki/File:${Uri.encodeComponent(dosya)}';
