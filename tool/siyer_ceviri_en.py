# Siyer Atlası İngilizce çevirisi (assets/siyer/siyer_tr.json ile aynı kimlikler).
# Çalıştırma: python tool/siyer_ceviri_yaz.py

KAYNAK = ("Sources: Ibn Hisham, al-Sira al-Nabawiyya; Presidency of Religious Affairs (Diyanet), The Life of "
          "Prophet Muhammad ﷺ; TDV Encyclopedia of Islam, related entries. Dates follow the majority of sources; "
          "where reports differ, the text says 'according to a report'. The Prophet and his Companions are never "
          "depicted; images show places only.")

DONEMLER = {
    "cocukluk": ("The Dawn of Mercy", "571 – 610 · From birth to prophethood"),
    "mekke": ("The Meccan Years", "610 – 622 · Revelation, call and patience"),
    "hicret": ("The Hijra", "622 · From Mecca to Medina"),
    "medine": ("The Medinan Years", "622 – 632 · The birth of a civilization"),
}

# id: (hicri, yas, baslik, yer, [anlatim], ibret)
DURAKLAR = {
    "dogum": ("Year of the Elephant", "Birth", "The Light Born in Mecca", "Mecca", [
        "The year was 571. Mecca was still talking about how Abraha's army of elephants, which had come months earlier to destroy the Kaaba, had been scattered. That very year, on a Monday morning in the month of Rabi al-Awwal, a child was born in the house of the Banu Hashim.",
        "His father Abdullah had passed away in Yathrib a few months before his birth, on the way back from a trade journey. When his mother Amina held her orphaned son, his grandfather Abd al-Muttalib carried him to the Kaaba and gave him a name rarely heard until that day: Muhammad, the one who is much praised.",
        "No one knew it yet, but that morning the one who would be sent as a mercy to all the worlds had drawn his first breath.",
    ], "Allah brings His mercy to birth in the midst of the greatest losses. A child born an orphan would become the refuge of all orphans."),
    "halime": ("", "Age 0 – 4", "Blessing in the Desert: Halima", "Land of the Banu Sa'd", [
        "The noble families of Mecca sent their children to wet nurses in the desert, so they would grow up in clean air and learn pure Arabic. That year, the women of the Banu Sa'd did not want to take an orphan; who would pay his wage?",
        "Halima hesitated at first too. But rather than return empty-handed, she took the orphan. According to a report, from that moment on her thin camel gave plenty of milk, and blessing poured into her tent in the middle of a drought.",
        "Young Muhammad grew up for four years in the silence of the desert, under the stars. All her life, Halima remembered him as the most beautiful memory of her motherhood.",
    ], "Whoever embraces the orphan no one wanted has embraced blessing itself."),
    "amine": ("", "Age 6 – 8", "A Grave at Abwa", "Abwa", [
        "He was six years old. His mother Amina took him to Yathrib to visit his father's grave. On the way back, at a place called Abwa, Amina fell ill and there, before her little son's eyes, she closed her eyes to this world.",
        "For a child, the longest road on earth is the road home from where he buried his mother. His nurse Umm Ayman brought him back to Mecca, and his grandfather Abd al-Muttalib held him close.",
        "Two years later he lost his grandfather too. This time his uncle Abu Talib took the eight-year-old orphan into his home, with a tenderness greater than he showed his own children. Years later, when the Prophet ﷺ visited his mother's grave, he wept, and those with him wept too.",
    ], "The heart that tastes pain earliest becomes the heart that understands the pain of others most deeply."),
    "sam": ("", "Age 12", "On the Road to Damascus", "Busra", [
        "He was twelve. His uncle Abu Talib took him along with the trade caravan heading to Damascus. For days they travelled through the heat of the desert.",
        "According to a report, when the caravan stopped at Busra, the monk Bahira saw in this boy certain signs he had read about in the scriptures, and urged Abu Talib to protect his nephew well.",
        "On this journey young Muhammad saw markets, cities, how people traded, and whether they kept their word or not. Early on, he learned how trade is to be carried out with honesty.",
    ], "Allah prepares His servants for their future duties from their childhood."),
    "fudul": ("", "Age 20", "Al-Amin and the Pact of the Virtuous", "Mecca", [
        "A merchant from Yemen brought goods to Mecca. One of Mecca's powerful men took his goods but did not pay. The stranger cried out for help beside the Kaaba.",
        "Then some of Mecca's leading men gathered in a house and swore an oath: whoever was wronged in Mecca, they would stand by him until his right was restored. This oath was called Hilf al-Fudul, the Pact of the Virtuous. Young Muhammad was there.",
        "Even after he became a prophet, he would say: If I were called to such a pact today, I would hasten to it again. The Meccans now called him by a single name: al-Amin, the trustworthy.",
    ], "Standing with the oppressed against injustice was his way even before prophethood."),
    "hatice": ("", "Age 25", "A Home with Khadija", "Mecca", [
        "Khadija, a respected and wealthy woman of Mecca, sent her trade caravans with people she trusted. She sent the young man everyone called al-Amin to Damascus. The caravan returned far more profitable than expected; but what truly moved Khadija was his honesty and character.",
        "Khadija proposed marriage to him. According to most sources, Muhammad was twenty-five and Khadija forty. This marriage, full of love and loyalty, lasted twenty-five years.",
        "In his hardest days, Khadija would be the first to believe in him, the one who gave her wealth and her life for his path. The Prophet ﷺ remembered her with longing all his life.",
    ], "Good character is the most precious wealth; a righteous spouse, the greatest support."),
    "hakem": ("", "Age 35", "Arbiter at the Kaaba", "The Kaaba", [
        "A flood had worn down the walls of the Kaaba. The tribes of Quraysh rebuilt it together. But when the time came to put the Black Stone back in place, a quarrel broke out: which tribe would have this honour? Swords were about to be drawn.",
        "At last they agreed: the first person to enter the Haram through that gate would be the arbiter. The first to enter was young Muhammad. Everyone was relieved: Al-Amin has come, we accept his judgement.",
        "He spread his cloak on the ground, placed the stone in the middle, and asked the chief of each tribe to hold one edge of the cloak. Together they lifted the stone; and he set it in place with his own blessed hands. A war turned into peace around a cloak.",
    ], "Wisdom is finding the solution in which everyone wins."),
    "hira": ("1st year of prophethood", "Age 40", "First Revelation at Hira: Read!", "Cave of Hira", [
        "As he approached forty, he came to love solitude. He would withdraw to the small cave of Hira at the top of the Mountain of Light and reflect for days. It was a night in the month of Ramadan.",
        "Suddenly Gabriel appeared in the cave and said to him: Read! He answered: I am not one who reads. The angel embraced him tightly and said the same thing three times. Then the first verses came down: Read in the name of your Lord who created!",
        "Trembling, he returned home: Cover me, cover me. Khadija covered him and spoke the words that entered history: By Allah, Allah will never disgrace you. You keep the ties of kinship, you carry the burden of the weak, you give to the poor, you honour the guest, and you help those on the path of truth. That night a new morning began for humanity.",
    ], "The first command of salvation is to read; and reading begins with the name of the Lord."),
    "ilkmuslumanlar": ("", "", "The First Believers", "Mecca · House of al-Arqam", [
        "The call began with those closest to him. The first to believe was Khadija. Then young Ali, who grew up in his home; Zayd, his freed slave and adopted son; and his dearest friend Abu Bakr.",
        "Abu Bakr said without the slightest hesitation: If he says it, it is true. Through his invitation, men such as Uthman, Abd al-Rahman ibn Awf and Sa'd ibn Abi Waqqas also became Muslims.",
        "For three years the call continued in secret. The Muslims gathered in the house of al-Arqam near the hill of Safa, learned the Quran and prayed in secret. A small house became the first school of a great civilization.",
    ], "Great changes begin with a few sincere hearts."),
    "safa": ("4th year of prophethood", "Age 43", "The Open Call from Mount Safa", "Mount Safa", [
        "When the command came, And warn your closest kindred, he climbed the hill of Safa and called the clans of Quraysh one by one. Everyone gathered.",
        "If I told you there was an army behind this mountain, would you believe me? he asked. They answered with one voice: Yes, we have never known you to lie. Then, he said, I am a warner to you before a severe punishment.",
        "From the crowd his uncle Abu Lahab shouted in anger, and the gathering broke up. From that day on, nothing in Mecca was the same. But he had made everyone admit that in forty years he had never once told a lie.",
    ], "The greatest proof of one who speaks the truth is his truthfulness in the past."),
    "sabir": ("", "", "Ahad, Ahad! and Abyssinia", "Mecca · Abyssinia", [
        "Pressure on the Muslims grew every day. They laid the slave Bilal on the burning sand and put a rock on his chest. A single word fell from his lips: Ahad, Ahad! Allah is One. Yasir and his wife Sumayya became the first martyrs of Islam.",
        "Passing by the family of Ammar, the Prophet ﷺ would say: Be patient, O family of Yasir, for your promised place is Paradise.",
        "In 615, a group of Muslims sought refuge with the Negus, the king of Abyssinia, known for his justice. The Meccans sent envoys after them. When Ja'far ibn Abi Talib recited verses from Surah Maryam before the king, the Negus wept and refused to hand the Muslims over.",
    ], "Faith can stand firm with a single word even under the heaviest torture: Allah is One."),
    "hamza_omer": ("6th year of prophethood", "", "Hamza and Umar", "Mecca", [
        "One day Abu Jahl heaped heavy insults on the Prophet ﷺ. When his uncle Hamza, returning from the hunt, heard of it, he went in anger, struck Abu Jahl on the head with his bow and said: I too follow his religion! Hamza became a Muslim that day.",
        "In those same days, Umar had girded his sword and was on his way to kill the Prophet ﷺ. On the way he learned that his sister had become a Muslim. He stormed into her house in fury, but the verses of Surah Ta-Ha being recited there softened his heart.",
        "Umar came to the house of al-Arqam not with his sword, but with his heart, and bore witness to the faith. That day, for the first time, the Muslims prayed openly beside the Kaaba.",
    ], "It is Allah who turns hearts; the harshest enemy can become the strongest friend."),
    "boykot": ("", "", "The Three-Year Boycott", "Valley of Abu Talib", [
        "Quraysh made a decision and hung it on the wall of the Kaaba: no one would trade with the Banu Hashim, marry them or speak to them. The Prophet ﷺ, the Muslims and the relatives who protected him had to withdraw to a narrow valley outside Mecca.",
        "For three years they suffered hunger. They ate the leaves of trees, and boiled and drank pieces of dried leather. The cries of the children could be heard from outside the valley.",
        "At last a few people of conscience in Mecca could no longer bear this injustice, and the boycott was lifted. According to a report, moths had eaten the document on the wall, all except the part where the name of Allah was written.",
    ], "However firmly the writ of injustice is hung, in the end it rots away."),
    "huzun": ("10th year of prophethood", "Age 49", "The Year of Sorrow", "Mecca · Jannat al-Mu'alla", [
        "Shortly after the boycott ended, his uncle Abu Talib, who had protected him for forty years, passed away. A few weeks later, Khadija, his companion of twenty-five years, the first to believe and his greatest supporter, also bid farewell to this world.",
        "The Prophet ﷺ laid her to rest with his own hands in the Hajun cemetery of Mecca, today's Jannat al-Mu'alla. This year was called Am al-Huzn, the Year of Sorrow.",
        "Even years later, whenever he remembered Khadija his eyes filled with tears, and he sent gifts to her friends: She believed in me when people denied me, and she supported me with her wealth when everyone else deprived me.",
    ], "Loyalty is to keep remembering those we love even after they are gone."),
    "taif": ("", "", "Stones on the Road to Ta'if", "Ta'if", [
        "When the doors closed in Mecca, he walked to Ta'if with his freed slave Zayd. Perhaps the people there would listen. But the leaders of Ta'if met him with mockery; they set the town's children and rabble upon him. He was stoned. His blessed feet were covered in blood.",
        "He took shelter in an orchard, raised his hands and made his most heartfelt prayer: O Allah, to You I complain of my weakness and my helplessness. If You are not angry with me, I do not care what befalls me.",
        "According to a report, at that moment the angel of the mountains came and said: If you wish, I will bring these two mountains down upon them. But he answered: No, I hope that Allah will bring forth from their descendants people who worship Him alone. Addas, the servant of the orchard's owner, brought him a bunch of grapes and became a Muslim that day.",
    ], "The one who is stoned has a prayer, not a curse; mercy is the greatest strength."),
    "mirac": ("", "", "The Night Journey and Ascension", "Mecca · Jerusalem · The Heavens", [
        "After the sorrows and the stones, one night his Lord invited him into His presence. He was taken from al-Masjid al-Haram to al-Masjid al-Aqsa in Jerusalem, and from there raised up through the heavens.",
        "On this journey he met the prophets and returned with a gift for his community: five daily prayers. Prayer became an ascension for every believer.",
        "The next morning, when he told of it, the Meccans mocked him. They went and asked Abu Bakr. He answered with a single sentence: If he said it, it is true. From that day on he was called al-Siddiq.",
    ], "After every hardship comes a gift from Allah; prayer is that gift renewed every day."),
    "akabe": ("", "", "The Pledge at Aqaba", "Mina · Aqaba", [
        "In the pilgrimage season, at a place called Aqaba in Mina, a few people from Yathrib listened to him and believed. The following year they came with twelve people and pledged not to associate partners with Allah, not to steal, and not to slander anyone.",
        "The Prophet ﷺ sent the young companion Mus'ab ibn Umayr to Yathrib with them. Within a year, Mus'ab had brought Islam to nearly every house in the city.",
        "At the second meeting at Aqaba in 622, more than seventy people of Medina pledged to protect him and the Muslims as they protected their own lives. The road to the Hijra was now open.",
    ], "The patience of one teacher can change the heart of an entire city."),
    "sevr": ("Hijra", "Age 52", "The Cave of Thawr: Do Not Grieve!", "Mount Thawr", [
        "The Meccans had decided to kill him. That night his house was surrounded. The Prophet ﷺ had Ali lie in his bed, told him to return the trusts to their owners, and left the house.",
        "With his dearest friend Abu Bakr, he took refuge in a cave on Mount Thawr, in the opposite direction from Medina. The pursuers came right up to the mouth of the cave. Abu Bakr whispered: O Messenger of Allah, if they bend down and look, they will see us.",
        "He answered calmly: What do you think of two, the third of whom is Allah? Do not grieve, Allah is with us. They stayed in the cave three days, then set out for Medina by the coastal road with their guide Abdullah ibn Urayqit.",
    ], "Trust in Allah after exhausting every means brings calm to the heart: Do not grieve, Allah is with us."),
    "kuba": ("Year 1", "", "Quba: The First Mosque", "Quba", [
        "For weeks the people of Medina had gone out of the city every morning, watching the road until the sun rose high. One day a voice rang out: O Arabs, the one you have been waiting for has come!",
        "The Prophet ﷺ stayed a few days in the village of Quba at the entrance of Medina. Here, carrying stones with his own blessed hands, he built the first mosque in the history of Islam.",
        "The Quran praised this mosque as the one founded on righteousness from the first day. Throughout his years in Medina, the Prophet ﷺ visited Quba every Saturday.",
    ], "The first stone of a new life is a place of prostration."),
    "medine": ("Year 1", "", "Arrival in Medina and Brotherhood", "Medina", [
        "He entered Medina on a Friday. Everyone wanted to host him in their own home. He let go of his camel's reins: Let her go, she is under command. The camel knelt in front of the house of Abu Ayyub al-Ansari.",
        "On the plot where the camel knelt, al-Masjid al-Nabawi was built. With pillars of palm trunks and a roof of palm leaves, this simple mosque became a house of worship, a school, a council and a guesthouse.",
        "Then he did something never seen before: he declared the Emigrants, who had left everything in Mecca, and the Ansar of Medina to be brothers. The Ansar shared their homes and orchards with their brothers. Yathrib was now called Madinat al-Nabi: the City of the Prophet.",
    ], "True brotherhood is being able to share what you have."),
    "kible": ("Year 2", "", "The Qibla Turns to the Kaaba", "Masjid al-Qiblatayn", [
        "For sixteen or seventeen months the Muslims prayed towards Jerusalem. The Prophet ﷺ often turned his face to the sky, longing in his heart for the qibla to be the Kaaba, built by Abraham.",
        "One day, while leading the noon prayer in the mosque of the Banu Salima, revelation came: Turn your face toward al-Masjid al-Haram. In the middle of the prayer, he turned towards the Kaaba together with the congregation.",
        "Since that day this mosque has been known as al-Qiblatayn, the mosque of the two qiblas. The qibla became the symbol of the community's hearts turning towards a single point.",
    ], "Allah knows His servant's heartfelt wish, and answers it when the time comes."),
    "bedir": ("Year 2 · 17 Ramadan", "", "Badr: The Day of Criterion", "Badr", [
        "It was the month of Ramadan. Some three hundred and ten Muslims, with two horses and about seventy camels, stood at the wells of Badr facing a Meccan army of a thousand.",
        "At night, while everyone slept, he raised his hands under the shelter and prayed until his cloak fell from his shoulder: O Allah, fulfil Your promise to me. If this small band perishes, there will be no one left on earth to worship You.",
        "The next day, on 17 Ramadan, Allah gave the few victory over the many. The Quran named that day the Day of Criterion, the day truth and falsehood were separated. The prisoners were granted freedom in return for teaching reading and writing.",
    ], "Victory comes not by numbers but by the help of Allah; and knowledge can be even a prisoner's ransom."),
    "uhud": ("Year 3", "", "Uhud: The Mountain We Love", "Mount Uhud", [
        "The Meccans came with three thousand men to avenge Badr. The Prophet ﷺ arranged his army with Mount Uhud at its back and placed fifty archers on the hill of Aynayn: Even if you see birds snatching us away, do not leave your place.",
        "At the start of the battle the Muslims had the upper hand. But seeing the enemy flee, most of the archers left the hill for the spoils. A cavalry attack from behind broke the ranks. The Prophet ﷺ was wounded and his blessed tooth was broken. His uncle Hamza fell as a martyr.",
        "Even so, he held no resentment towards Uhud. Returning to Medina, he looked at the mountain and said: Uhud is a mountain that loves us, and we love it.",
    ], "The price of disobedience is heavy; but even pain cannot end love."),
    "hendek": ("Year 5", "", "The Trench: A Victory Dug in Hunger", "Medina · Mount Sal'", [
        "An allied army of ten thousand was marching on Medina. Salman al-Farisi offered an idea: Let us dig a trench on the open side of the city. The Prophet ﷺ took up a pickaxe himself and carried earth with the companions.",
        "The hunger was so severe that the companions had tied stones to their stomachs. When one of them uncovered his stomach to show his stone, the Prophet ﷺ uncovered his own: there were two stones on his.",
        "Medina remained under siege for weeks. At last a violent wind tore up the enemy's tents and put out their fires. The army withdrew. This was the last attack of the Meccans on Medina.",
    ], "A leader is the one who carries the heaviest load at the very front."),
    "hudeybiye": ("Year 6", "", "Hudaybiyya: A Clear Victory", "Hudaybiyya", [
        "Fourteen hundred companions, dressed in ihram, set out for Mecca to perform umrah. But the Meccans blocked their way at Hudaybiyya. When news came that Uthman, sent as envoy, had been killed, they pledged loyalty unto death beneath a tree: the Pledge of Ridwan.",
        "Then a treaty was made. Its terms seemed to be against the Muslims: they would return that year without performing umrah, and would send back those who fled from Mecca. The companions were deeply saddened.",
        "But on the way back, Surah al-Fath was revealed: Indeed, We have given you a clear victory. In the two years of peace that followed, more people embraced Islam than had done so until then.",
    ], "Sometimes a patience that looks like defeat opens the door to victory."),
    "mektuplar": ("Year 7", "", "Letters to the Kings", "From Medina to the world", [
        "After the peace of Hudaybiyya, the Prophet ﷺ sent letters inviting the rulers of his time to Islam: to Heraclius, the Byzantine emperor; to Khosrow, the Persian king; to Muqawqis, the ruler of Egypt; and to the Negus of Abyssinia.",
        "He had a seal made for the letters. On it were three words, one beneath the other: Allah, Messenger, Muhammad.",
        "The letters were received differently. Some kept them with respect, some sent gifts, and some tore them up in anger. But the call that rose from the Arabian Peninsula had now reached the whole world.",
    ], "The call to truth reaches even the most powerful, with courtesy."),
    "hayber": ("Year 7", "", "Khaybar", "Khaybar", [
        "Khaybar was an oasis north of Medina, surrounded by strong fortresses, and it had become the centre of the alliances formed against Medina.",
        "After a siege of many days, the Prophet ﷺ said: Tomorrow I will give the banner to a man who loves Allah and His Messenger, and whom Allah and His Messenger love. The next morning he gave the banner to Ali, and the fortresses were conquered.",
        "The people of Khaybar stayed on their land and continued to work it, on condition of giving half of the harvest. The conquest was completed not with revenge, but with justice.",
    ], "True strength is remaining just after victory."),
    "fetih": ("Year 8 · Ramadan", "", "The Conquest of Mecca: No Blame Today", "Mecca", [
        "The Meccans had broken the Treaty of Hudaybiyya. In the month of Ramadan, an army of ten thousand marched on Mecca. The Prophet ﷺ entered the city on his camel, head bowed in such humility that his forehead almost touched the saddle.",
        "As he toppled the three hundred and sixty idols in the Kaaba one by one, he recited the verse: Truth has come, and falsehood has departed. Bilal, in the city where he had once been tortured, climbed onto the Kaaba and called the adhan.",
        "Then he turned to the Meccans who for years had tormented him, driven him from his homeland and killed his companions: What do you think I will do with you? I say as my brother Joseph said: No blame upon you today. Go, you are all free.",
    ], "The greatest victory is to forgive when power is in your hands."),
    "tebuk": ("Year 9", "", "Tabuk: The Army of Hardship", "Tabuk", [
        "News came that Byzantium had gathered a great army. It was summer, the heat was scorching, the dates had ripened and the road was very long. This expedition was called Jaysh al-Usra, the army of hardship.",
        "The Prophet ﷺ asked for help. Umar brought half of his wealth. Abu Bakr brought everything he had. Asked, What have you left for your family? he answered: I have left them Allah and His Messenger. Uthman equipped a large part of the army on his own.",
        "The army of thirty thousand reached Tabuk, but the Byzantine army did not come out to meet them. This march showed everyone the strength of Islam in the Arabian Peninsula.",
    ], "Sacrifice is measured by what is given in hard times."),
    "veda": ("Year 10 · Dhu al-Hijjah", "Age 63", "The Farewell Pilgrimage and Sermon", "Arafat", [
        "More than a hundred thousand Muslims came with him to Mecca for the pilgrimage. At Arafat, near the Mount of Mercy, he addressed humanity for the last time from the back of his camel.",
        "Your lives, your property and your honour are sacred, as sacred as this month and this city of yours, he said. Fear Allah concerning the rights of women, he said. An Arab has no superiority over a non-Arab, nor a white over a black; superiority is only in piety, he said.",
        "Then he asked the crowd: Have I conveyed the message? A hundred thousand voices rose: Yes, you have conveyed it. He raised his finger to the sky: Bear witness, O Allah, bear witness. That day the verse announcing the completion of the religion was revealed.",
    ], "All people are equal like the teeth of a comb; superiority is only in piety."),
    "vefat": ("Year 11 · Rabi al-Awwal", "Age 63", "Journey to the Highest Companion", "Medina · Room of Aisha", [
        "A few months after the Farewell Pilgrimage he fell ill. Even as his fever rose, he thought of his community. In his last days he drew back the curtain, looked at his companions lined up in prayer behind Abu Bakr, and smiled. Seeing them in prayer was the light of his eyes.",
        "Among his last words were these: Take care of the prayer, the prayer; and treat well those under your care. And then, in the arms of Aisha, his eyes raised upward, he whispered: O Allah, the Highest Companion.",
        "Medina was shaken. Even Umar did not want to believe it. Abu Bakr went out to the mosque and called: Whoever worshipped Muhammad, let him know that Muhammad has died. Whoever worships Allah, let him know that Allah is Ever-Living and does not die. Today he rests beside his mosque, next to the Rawdah. And every day the same words rise from millions of lips: Allahumma salli ala Muhammad.",
    ], "He is gone, but the Quran and the Sunnah he left behind light our way until the Day of Judgement."),
}
