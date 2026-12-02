extends Node
## Ŏyin ma'lumotlari: qabilalar, unitlar, texnologiyalar, joy turlari.
## Matnlar yangi özbek lotin alifbosida.

const TRIBES := {
	"ming": {
		"name": "Ming", "color": Color(0.20, 0.62, 0.30),
		"techs": ["meva"], "start_unit": "kamonci",
		"bonus_res": "fruit",
		"cities": ["Qöqon", "Marğilon", "Andijon", "Namangan", "Xöjand", "Ösh", "Isfara", "Rişton", "Quva", "Asaka"],
		"history": "Özbek uruği. Qöqon xonligi (1709–1876) hukmdorlari Ming sulolasidan çiqqan. Markazi — Farğona vodiysi, boğlari va mevalari bilan mashhur.",
	},
	"barlos": {
		"name": "Barlos", "color": Color(0.16, 0.38, 0.80),
		"techs": ["meva", "yol"], "start_unit": "jangci",
		"bonus_res": "fruit",
		"cities": ["Şahrisabz", "Samarqand", "Hirot", "Termiz", "Jizzax", "Kitob", "Ğuzor", "Qarşi", "Denov", "Kesh"],
		"history": "Turk-möğul uruği. Amir Temur şu uruğdan çiqqan. Temuriylar davlati (1370–1507) Samarqandni dunyoning eng gözal şaharlaridan biriga aylantirgan.",
	},
	"qongirot": {
		"name": "Qönğirot", "color": Color(0.85, 0.65, 0.15),
		"techs": ["chorva"], "start_unit": "jangci",
		"bonus_res": "animal",
		"cities": ["Xiva", "Urganç", "Xonqa", "Hazorasp", "Pitnak", "Ğurlan", "Boysun", "Şovot", "Yangiariq", "Qöşköpir"],
		"history": "Özbek uruği. Xiva xonligini Qönğirot sulolasi (1804–1920) boşqargan. \"Alpomiş\" dostonining qahramoni Qönğirot elidan.",
	},
	"mangit": {
		"name": "Manğit", "color": Color(0.55, 0.20, 0.60),
		"techs": ["pishloq"], "start_unit": "jangci",
		"bonus_res": "cow",
		"cities": ["Buxoro", "Karmana", "Ğijduvon", "Vobkent", "Kogon", "Romitan", "Qoraköl", "Şofirkon", "Jondor", "Olot"],
		"history": "Özbek uruği. Buxoro amirligini Manğit sulolasi (1756–1920) boşqargan. Buxoro Ipak yölining eng katta savdo markazlaridan biri bölgan.",
	},
	"qipchoq": {
		"name": "Qipçoq", "color": Color(0.80, 0.30, 0.18),
		"techs": ["otcilik"], "start_unit": "otliq",
		"bonus_res": "animal",
		"cities": ["Saroy", "Sığnoq", "Otror", "Sabron", "Sozoq", "Yassi", "Taroz", "Jand", "Sauran", "Qarnoq"],
		"history": "Qipçoqlar Qora dengizdan Irtişgaça çözilgan Daşti Qipçoq çöllarida yaşagan. Misrda Qipçoq mamluklari öz davlatini qurgan.",
	},
	"qoraqalpoq": {
		"name": "Qoraqalpoq", "color": Color(0.10, 0.65, 0.70),
		"techs": ["baliq"], "start_unit": "jangci",
		"bonus_res": "fish",
		"cities": ["Nukus", "Xöjayli", "Çimboy", "Taxtaköpir", "Möynoq", "Törtköl", "Beruniy", "Kegeyli", "Qanliköl", "Amudaryo"],
		"history": "Orol dengizi böyida yaşovçi turkiy xalq. \"Qirq qiz\" dostonida botir qiz Gulayim qirq dugonasi bilan yurtni duşmandan himoya qiladi.",
	},
	"qirgiz": {
		"name": "Qirğiz", "color": Color(0.85, 0.15, 0.25),
		"techs": ["tog", "kon"], "start_unit": "jangci",
		"bonus_res": "ore",
		"cities": ["Bolosağun", "Talas", "Narin", "Issiqköl", "Tokmoq", "Kemin", "Jalolobod", "Atbaşi", "Özgan", "Botken"],
		"history": "Tyan-Şan toğlarida yaşovçi turkiy xalq. \"Manas\" dostoni — dunyodagi eng uzun dostonlardan biri. Berkut bilan ov qiliş (berkutçilik) qadimiy an'ana.",
	},
	"uygur": {
		"name": "Uyğur", "color": Color(0.30, 0.75, 0.55),
		"techs": ["kon"], "start_unit": "jangci",
		"bonus_res": "ore",
		"cities": ["Qoşğar", "Turfon", "Xötan", "Yorkent", "Oqsuv", "Kuçar", "Ğulja", "Qumul", "Urumçi", "Qorasahr"],
		"history": "Uyğur xoqonligi (744–840) Markaziy Osiyoning qudratli davlatlaridan bölgan. Xötan nefriti (qimmatbaho yaşil tosh) ming yillar davomida mashhur.",
	},
	"oguz": {
		"name": "Öğuz", "color": Color(0.70, 0.10, 0.10),
		"techs": ["baliq", "kemasozlik"], "start_unit": "jangci",
		"bonus_res": "fish",
		"cities": ["Marv", "Nisa", "Ganja", "Konya", "Bursa", "Tabriz", "Aşxobod", "Boku", "Sinop", "Izmir"],
		"history": "Öğuzlar — turkman, ozarbayjon va turklarning ajdodlari. Saljuqiylar va Usmonli davlatini qurishgan. Afsonaga köra, Öğuzxon qöşinini kök böri boşlab borgan.",
	},
	"saxa": {
		"name": "Saxa", "color": Color(0.55, 0.75, 0.95),
		"techs": ["chorva", "ormon"], "start_unit": "jangci",
		"bonus_res": "animal",
		"cities": ["Yoqutsk", "Vilyuysk", "Olyokminsk", "Verxoyansk", "Oymyakon", "Neryungri", "Mirniy", "Tiksi", "Lensk", "Aldan"],
		"history": "Saxalar (yoqutlar) Sibirdagi Lena daryosi böyida, dunyoning eng sovuq yerlarida yaşovçi turkiy xalq. Yoqutiston muzliklarida mamont qoldiqlari topiladi.",
	},
	"tatar": {
		"name": "Tatar", "color": Color(0.45, 0.30, 0.15),
		"techs": ["ormon"], "start_unit": "jangci",
		"bonus_res": "animal",
		"cities": ["Qozon", "Bulğor", "Bilar", "Suvar", "Çistay", "Alabuğa", "Qasimov", "Ağriz", "Menzelinsk", "Bua"],
		"history": "Tatarlar Volga Bulğoriyasi va Qozon xonligi (1438–1552) vorislari. Qozon gerbida qanotli ajdar — Zilant tasvirlangan.",
	},
}

const TRIBE_ORDER := ["ming", "barlos", "qongirot", "mangit", "qipchoq", "qoraqalpoq", "qirgiz", "uygur", "oguz", "saxa", "tatar"]

## Unitlar. range = hujum masofasi, sym = belgisi.
## ------------------------------------------------------------------ UNITLAR
## kind: land | naval | guardian
## model: char (KayKit qahramoni), show (körinadigan qurollar), extra (kod bilan qurol),
##        mount (ot), beast (Qöriqçi jonzot), ship (kema turi)
const UNITS := {
	# --- umumiy quruqlik unitlari
	"jangci":   {"name": "Jangçi", "sym": "J", "hp": 10, "atk": 2.0, "def": 2.0, "move": 1, "range": 1, "cost": 2, "tech": "", "kind": "land",
		"model": {"char": "Barbarian", "show": ["1H_Axe", "Barbarian_Round_Shield", "Barbarian_Hat"]}, "attack_anim": "1H_Melee_Attack_Chop"},
	"kamonci":  {"name": "Kamonçi", "sym": "K", "hp": 10, "atk": 2.0, "def": 1.0, "move": 1, "range": 2, "cost": 3, "tech": "kamon", "kind": "land",
		"model": {"char": "Rogue_Hooded", "show": ["2H_Crossbow", "Rogue_Cape"]}, "attack_anim": "2H_Ranged_Shoot", "ranged": "arrow"},
	"otliq":    {"name": "Otliq", "sym": "O", "hp": 10, "atk": 2.0, "def": 1.0, "move": 2, "range": 1, "cost": 3, "tech": "otcilik", "kind": "land",
		"model": {"char": "Barbarian", "show": ["1H_Axe", "Barbarian_Hat"], "mount": "horse"}, "attack_anim": "1H_Melee_Attack_Slice_Horizontal", "mounted": true},
	"nayzaci":  {"name": "Nayzaçi", "sym": "N", "hp": 10, "atk": 2.0, "def": 2.0, "move": 1, "range": 1, "cost": 4, "tech": "nayza", "kind": "land",
		"model": {"char": "Knight", "show": ["Rectangle_Shield", "Knight_Helmet"], "extra": "spear"}, "attack_anim": "1H_Melee_Attack_Stab", "anti_horse": true},
	"askar":    {"name": "Qalqonçi", "sym": "Q", "hp": 15, "atk": 1.0, "def": 3.0, "move": 1, "range": 1, "cost": 4, "tech": "qalqon", "kind": "land",
		"model": {"char": "Knight", "show": ["Badge_Shield", "1H_Sword", "Knight_Helmet"]}, "attack_anim": "1H_Melee_Attack_Chop"},
	"qilichboz":{"name": "Qiliçboz", "sym": "Ş", "hp": 15, "atk": 3.0, "def": 3.0, "move": 1, "range": 1, "cost": 5, "tech": "temir", "kind": "land",
		"model": {"char": "Knight", "show": ["1H_Sword", "Round_Shield", "Knight_Helmet", "Knight_Cape"]}, "attack_anim": "1H_Melee_Attack_Slice_Diagonal"},
	"ogir":     {"name": "Oğir otliq", "sym": "Ğ", "hp": 15, "atk": 3.5, "def": 1.0, "move": 3, "range": 1, "cost": 8, "tech": "zirh", "kind": "land",
		"model": {"char": "Knight", "show": ["2H_Sword", "Knight_Helmet", "Knight_Cape"], "mount": "horse"}, "attack_anim": "2H_Melee_Attack_Slice", "mounted": true},
	"top":      {"name": "Töp", "sym": "T", "hp": 10, "atk": 4.0, "def": 1.0, "move": 1, "range": 3, "cost": 8, "tech": "mexanika", "kind": "land",
		"model": {"char": "Barbarian", "show": [], "extra": "cannon"}, "attack_anim": "Interact", "ranged": "ball"},
	# --- dengiz
	"qayiq":    {"name": "Qayiq", "sym": "⛵", "hp": 10, "atk": 1.0, "def": 1.0, "move": 2, "range": 2, "cost": 0, "tech": "baliq", "kind": "naval",
		"model": {"ship": "boat"}, "ranged": "arrow", "buyable": false},
	"bombard":  {"name": "Bombardimonçi kema", "sym": "B", "hp": 10, "atk": 3.0, "def": 1.0, "move": 2, "range": 3, "cost": 8, "tech": "dengiztop", "kind": "naval",
		"model": {"ship": "bomber"}, "ranged": "ball", "splash": true},
	"kema":     {"name": "Jang kemasi", "sym": "D", "hp": 15, "atk": 2.5, "def": 2.0, "move": 3, "range": 2, "cost": 7, "tech": "kemasozlik", "kind": "naval",
		"model": {"ship": "war"}, "ranged": "ball"},
	"admiral":  {"name": "Admiral kemasi", "sym": "A", "hp": 30, "atk": 4.0, "def": 4.0, "move": 2, "range": 2, "cost": 15, "tech": "admiral", "kind": "naval",
		"model": {"ship": "admiral"}, "ranged": "ball"},
	# --- qabila maxsus unitlari
	"mergan":   {"name": "Mergan", "sym": "M", "hp": 10, "atk": 2.5, "def": 1.0, "move": 1, "range": 3, "cost": 5, "tech": "", "kind": "land", "tribe": "ming",
		"model": {"char": "Rogue", "show": ["2H_Crossbow", "Rogue_Cape"], "tint": "cape"}, "attack_anim": "2H_Ranged_Shoot", "ranged": "arrow",
		"desc": "Uzoqqa (3 katak) aniq otadi."},
	"navkar":   {"name": "Navkar", "sym": "V", "hp": 15, "atk": 3.5, "def": 3.0, "move": 1, "range": 1, "cost": 6, "tech": "", "kind": "land", "tribe": "barlos",
		"model": {"char": "Knight", "show": ["2H_Sword", "Knight_Helmet", "Knight_Cape"]}, "attack_anim": "2H_Melee_Attack_Chop",
		"desc": "Temuriylarning saralangan jangçisi."},
	"alp":      {"name": "Alp", "sym": "L", "hp": 20, "atk": 4.0, "def": 3.0, "move": 1, "range": 1, "cost": 8, "tech": "", "kind": "land", "tribe": "qongirot",
		"model": {"char": "Barbarian", "show": ["2H_Axe", "Barbarian_Cape", "Barbarian_Hat"]}, "attack_anim": "2H_Melee_Attack_Spin",
		"desc": "Alpomiş kabi bahodir: soğlig'i köp."},
	"sarboz":   {"name": "Sarboz", "sym": "S", "hp": 12, "atk": 3.0, "def": 2.0, "move": 1, "range": 2, "cost": 6, "tech": "", "kind": "land", "tribe": "mangit",
		"model": {"char": "Rogue", "show": ["1H_Crossbow", "Knife"]}, "attack_anim": "1H_Ranged_Shoot", "ranged": "arrow",
		"desc": "Buxoro amirining askari, uzoqdan uradi."},
	"mamluk":   {"name": "Mamluk", "sym": "U", "hp": 12, "atk": 3.0, "def": 1.5, "move": 3, "range": 1, "cost": 6, "tech": "", "kind": "land", "tribe": "qipchoq",
		"model": {"char": "Knight", "show": ["1H_Sword", "Round_Shield", "Knight_Helmet"], "mount": "horse"}, "attack_anim": "1H_Melee_Attack_Slice_Horizontal", "mounted": true, "dash": true,
		"desc": "Hujumdan keyin ham yura oladi."},
	"qirqqiz":  {"name": "Qirq qiz jangçisi", "sym": "Z", "hp": 10, "atk": 3.0, "def": 2.0, "move": 2, "range": 1, "cost": 5, "tech": "", "kind": "land", "tribe": "qoraqalpoq",
		"model": {"char": "Rogue", "show": ["Knife", "Knife_Offhand", "Rogue_Cape"]}, "attack_anim": "Dualwield_Melee_Attack_Slice",
		"desc": "Gulayimning tez va çaqqon dugonalari."},
	"berkutci": {"name": "Berkutçi", "sym": "E", "hp": 10, "atk": 2.5, "def": 1.5, "move": 1, "range": 2, "cost": 5, "tech": "", "kind": "land", "tribe": "qirgiz",
		"model": {"char": "Barbarian", "show": ["Barbarian_Hat"], "extra": "eagle"}, "attack_anim": "Throw", "ranged": "eagle", "mountain": true,
		"desc": "Burgut bilan ov qiladi, toğlarda erkin yuradi."},
	"nefrit":   {"name": "Nefrit qalqonli", "sym": "F", "hp": 15, "atk": 1.5, "def": 4.0, "move": 1, "range": 1, "cost": 5, "tech": "", "kind": "land", "tribe": "uygur",
		"model": {"char": "Knight", "show": ["Spike_Shield", "1H_Sword", "Knight_Helmet"], "tint": "shield"}, "attack_anim": "Block_Attack",
		"desc": "Xötan nefritidan qalqon: juda mustahkam."},
	"yeniceri": {"name": "Yeniçeri", "sym": "Y", "hp": 12, "atk": 3.0, "def": 2.5, "move": 1, "range": 2, "cost": 7, "tech": "", "kind": "land", "tribe": "oguz",
		"model": {"char": "Knight", "show": ["2H_Sword"], "extra": "musket"}, "attack_anim": "2H_Ranged_Shoot", "ranged": "ball",
		"desc": "Usmonli piyoda qöşini: miltiqdan uradi."},
	"muzovci":  {"name": "Muz ovçisi", "sym": "H", "hp": 12, "atk": 3.0, "def": 2.0, "move": 1, "range": 1, "cost": 5, "tech": "", "kind": "land", "tribe": "saxa",
		"model": {"char": "Barbarian", "show": ["1H_Axe", "1H_Axe_Offhand", "Barbarian_Cape"]}, "attack_anim": "Dualwield_Melee_Attack_Chop", "forest": true,
		"desc": "Örmon va toğlarda tözmay yuradi."},
	"bulgor":   {"name": "Bulğor zirhlisi", "sym": "R", "hp": 18, "atk": 2.5, "def": 3.5, "move": 1, "range": 1, "cost": 7, "tech": "", "kind": "land", "tribe": "tatar",
		"model": {"char": "Knight", "show": ["1H_Sword", "Rectangle_Shield", "Knight_Helmet", "Knight_Cape"]}, "attack_anim": "1H_Melee_Attack_Chop",
		"desc": "Oğir zirhli Volga jangçisi."},
	# --- Qöriqçilar (şahar 5-darajada paydo böladi)
	"humo":     {"name": "Humo qushi", "sym": "♦", "hp": 25, "atk": 3.0, "def": 3.0, "move": 3, "range": 1, "kind": "guardian", "tribe": "ming", "fly": true, "heal": true,
		"model": {"beast": "eagle", "color": Color(1.0, 0.8, 0.2), "scale": 2.0}, "desc": "Uçadi, yonidagi öz unitlarini davolaydi."},
	"sher":     {"name": "Şerdor şeri", "sym": "♦", "hp": 30, "atk": 5.0, "def": 3.0, "move": 2, "range": 1, "kind": "guardian", "tribe": "barlos",
		"model": {"beast": "wolf", "color": Color(0.95, 0.7, 0.3), "scale": 1.6}, "desc": "Samarqanddagi Şerdor madrasasidagi şer."},
	"boychibor":{"name": "Boyçibor", "sym": "♦", "hp": 30, "atk": 4.0, "def": 3.0, "move": 4, "range": 1, "kind": "guardian", "tribe": "qongirot",
		"model": {"beast": "horse", "color": Color(0.9, 0.85, 0.75), "scale": 1.4}, "desc": "Alpomişning qanotsiz uçqur oti."},
	"tulpor":   {"name": "Tulpor", "sym": "♦", "hp": 28, "atk": 4.0, "def": 3.0, "move": 3, "range": 1, "kind": "guardian", "tribe": "mangit", "fly": true,
		"model": {"beast": "horse", "color": Color(0.95, 0.95, 1.0), "scale": 1.4, "wings": true}, "desc": "Qanotli ot — uçadi."},
	"burgut":   {"name": "Dala burguti", "sym": "♦", "hp": 25, "atk": 4.0, "def": 2.0, "move": 4, "range": 1, "kind": "guardian", "tribe": "qipchoq", "fly": true,
		"model": {"beast": "eagle", "color": Color(0.55, 0.4, 0.25), "scale": 2.2}, "desc": "Daşt burguti — çaqqon va uzoqni köradi."},
	"gulayim":  {"name": "Gulayim botir", "sym": "♦", "hp": 30, "atk": 5.0, "def": 4.0, "move": 2, "range": 1, "kind": "guardian", "tribe": "qoraqalpoq",
		"model": {"char": "Rogue_Hooded", "show": ["Knife", "Knife_Offhand", "Rogue_Cape"], "scale": 1.5}, "attack_anim": "Dualwield_Melee_Attack_Stab",
		"desc": "\"Qirq qiz\" dostonining qahramoni."},
	"qoplon":   {"name": "Qor qoploni", "sym": "♦", "hp": 28, "atk": 5.0, "def": 3.0, "move": 3, "range": 1, "kind": "guardian", "tribe": "qirgiz", "mountain": true,
		"model": {"beast": "wolf", "color": Color(0.92, 0.92, 0.95), "scale": 1.6}, "desc": "Tyan-Şan toğlarining xoni."},
	"ajdaho":   {"name": "Ajdaho", "sym": "♦", "hp": 30, "atk": 4.0, "def": 3.0, "move": 2, "range": 2, "kind": "guardian", "tribe": "uygur", "fly": true, "splash": true,
		"model": {"beast": "dragon", "color": Color(0.3, 0.8, 0.5), "scale": 1.6}, "ranged": "fire", "desc": "Olov purkaydi, yonidagilarga ham tegadi."},
	"kokbori":  {"name": "Kök böri", "sym": "♦", "hp": 30, "atk": 4.5, "def": 3.0, "move": 3, "range": 1, "kind": "guardian", "tribe": "oguz",
		"model": {"beast": "wolf", "color": Color(0.55, 0.62, 0.72), "scale": 1.7}, "desc": "Öğuzxon qöşinini boşlagan kök böri."},
	"mamont":   {"name": "Mamont", "sym": "♦", "hp": 40, "atk": 4.0, "def": 4.0, "move": 1, "range": 1, "kind": "guardian", "tribe": "saxa",
		"model": {"beast": "mammoth", "color": Color(0.45, 0.3, 0.2), "scale": 1.0}, "desc": "Juda qalin teri, devorlarni buzadi."},
	"zilant":   {"name": "Zilant", "sym": "♦", "hp": 32, "atk": 4.5, "def": 3.0, "move": 3, "range": 2, "kind": "guardian", "tribe": "tatar", "fly": true, "splash": true,
		"model": {"beast": "dragon", "color": Color(0.75, 0.2, 0.2), "scale": 1.7}, "ranged": "fire", "desc": "Qozon gerbidagi qanotli ajdar."},
}
const UNIT_ORDER := ["jangci", "kamonci", "otliq", "nayzaci", "askar", "qilichboz", "ogir", "top", "bombard", "kema", "admiral"]

const SPECIAL := {"ming": "mergan", "barlos": "navkar", "qongirot": "alp", "mangit": "sarboz", "qipchoq": "mamluk",
	"qoraqalpoq": "qirqqiz", "qirgiz": "berkutci", "uygur": "nefrit", "oguz": "yeniceri", "saxa": "muzovci", "tatar": "bulgor"}
const GUARDIAN := {"ming": "humo", "barlos": "sher", "qongirot": "boychibor", "mangit": "tulpor", "qipchoq": "burgut",
	"qoraqalpoq": "gulayim", "qirgiz": "qoplon", "uygur": "ajdaho", "oguz": "kokbori", "saxa": "mamont", "tatar": "zilant"}

## Suvdagi (qayiqqa aylangan) quruqlik uniti
const BOAT := {"atk": 1.0, "def": 1.0, "move": 2, "range": 2}

## ------------------------------------------------------------------ TEXNOLOGIYA DARAXTI
## Har yöl: ildiz -> ikki şox (har şoxda 2 bosqiç) -> mahorat
const PATHS := [
	{"key": "shamol", "name": "Şamol",  "root": "otcilik", "a": ["yol", "karvon"],       "b": ["zirh", "chavandoz"],   "mastery": "Barça unitlar +1 yuriş"},
	{"key": "suv",    "name": "Suv",    "root": "baliq",   "a": ["kemasozlik", "admiral"], "b": ["dengiztop", "baliqferma"], "mastery": "Kemalar +1 hujum"},
	{"key": "yashil", "name": "Yaşil",  "root": "meva",    "a": ["dehqon", "tegirmon"],  "b": ["ormon", "duradgor"],   "mastery": "Fermalar va kulbalar +1 aholi"},
	{"key": "tuproq", "name": "Tuproq", "root": "kamon",   "a": ["mexanika", "porox"],   "b": ["qalqon", "qorgon"],    "mastery": "Kamonçi va töplar +1 köriş"},
	{"key": "olov",   "name": "Olov",   "root": "chorva",  "a": ["pishloq", "yaylov"],   "b": ["nayza", "harbiy"],     "mastery": "Otliqlar 150% himoya"},
	{"key": "temir",  "name": "Temir",  "root": "tog",     "a": ["kon", "temir"],        "b": ["tosh", "rasadxona"],   "mastery": "Qiliçboz va nayzaçilar 150% tiklaniş"},
]

const TECHS := {
	"otcilik":    {"name": "Otçilik",       "desc": "Otliq unitini oçadi."},
	"yol":        {"name": "Yöl quriş",     "desc": "Quruqlikda yöl quriş (2 oltin). Yöldan yölga yuriş yarim narx."},
	"karvon":     {"name": "Karvon",        "desc": "Har şahar +1 oltin. Ipak yöli karvonlari Samarqand va Buxoroni boyitgan."},
	"zirh":       {"name": "Zirhli ot",     "desc": "Oğir otliq unitini oçadi."},
	"chavandoz":  {"name": "Çavandozlik",   "desc": "Otliqlar hujumdan keyin ham yura oladi."},
	"baliq":      {"name": "Baliqçilik",    "desc": "Baliq ovlaş (2 oltin). Port quriş (5 oltin) — unitlar suvga tuşib qayiqqa aylanadi."},
	"kemasozlik": {"name": "Kemasozlik",    "desc": "Jang kemasi unitini oçadi, kemalar okeanga çiqadi."},
	"admiral":    {"name": "Admirallik",    "desc": "Admiral kemasini oçadi."},
	"dengiztop":  {"name": "Dengiz töpi",   "desc": "Bombardimonçi kemani oçadi."},
	"baliqferma": {"name": "Baliq fermasi", "desc": "Sayoz suvda baliq fermasi (5 oltin, +2 aholi)."},
	"meva":       {"name": "Meva teriş",    "desc": "Meva teriş (2 oltin, +1 aholi)."},
	"dehqon":     {"name": "Dehqonçilik",   "desc": "Ekin dalasida ferma quriş (5 oltin, +2 aholi)."},
	"tegirmon":   {"name": "Tegirmon",      "desc": "Fermalar yonida tegirmon (5 oltin, +1 aholi har ferma uçun)."},
	"ormon":      {"name": "Örmonçilik",    "desc": "Örmonda yoğoç kulbasi (3 oltin, +1 aholi)."},
	"duradgor":   {"name": "Duradgorlik",   "desc": "Kulbalar yonida duradgorxona (5 oltin, +1 aholi har kulba uçun)."},
	"kamon":      {"name": "Kamon",         "desc": "Kamonçi unitini oçadi."},
	"mexanika":   {"name": "Mexanika",      "desc": "Töp unitini oçadi. Samarqand ustalari mancaniq va töplar yasagan."},
	"porox":      {"name": "Porox",         "desc": "Töplar +1 hujum."},
	"qalqon":     {"name": "Qalqon",        "desc": "Qalqonçi unitini oçadi."},
	"qorgon":     {"name": "Qörğon",        "desc": "Şaharga qörğon devori quriş (5 oltin): şahardagi unit 4 barobar himoya."},
	"chorva":     {"name": "Çorvaçilik",    "desc": "Yovvoyi hayvonlarni ovlaş (2 oltin, +1 aholi)."},
	"pishloq":    {"name": "Pişloq",        "desc": "Qoramoldan sut va pişloq (2 oltin, +1 aholi)."},
	"yaylov":     {"name": "Yaylov",        "desc": "Tekislikda yaylov quriş (4 oltin, +1 aholi)."},
	"nayza":      {"name": "Nayza",         "desc": "Nayzaçi unitini oçadi (otliqlarga qarşi ikki barobar kuçli)."},
	"harbiy":     {"name": "Harbiy tartib", "desc": "Unitlar har navbat +2 köproq tiklanadi."},
	"tog":        {"name": "Toğğa çiqiş",   "desc": "Unitlar toğlarga çiqa oladi. Toğda +50% himoya."},
	"kon":        {"name": "Kon",           "desc": "Ruda konini quriş (5 oltin, +2 aholi)."},
	"temir":      {"name": "Temirçilik",    "desc": "Qiliçboz unitini oçadi."},
	"tosh":       {"name": "Toşyonar",      "desc": "Rudasiz toğda karyer (4 oltin, +1 aholi)."},
	"rasadxona":  {"name": "Rasadxona",     "desc": "Barça şaharlar +3 köriş. Ulug'bek rasadxonasi (1420-yillar) yulduzlar jadvalini tuzgan."},
}

const TERRAIN := {
	"field": "Tekislik", "forest": "Örmon", "mountain": "Toğ", "shallow": "Sayoz suv", "ocean": "Okean",
}

const RESOURCES := {
	"fruit": "Meva", "crop": "Ekin dalasi", "cow": "Qoramol", "animal": "Yovvoyi hayvon",
	"ore": "Ruda", "fish": "Baliq",
}

const HARVEST := {
	"fruit":  {"name": "Meva teriş",       "cost": 2, "pop": 1, "tech": "meva"},
	"animal": {"name": "Ov qiliş",          "cost": 2, "pop": 1, "tech": "chorva"},
	"cow":    {"name": "Sut va pişloq",     "cost": 2, "pop": 1, "tech": "pishloq"},
	"fish":   {"name": "Baliq ovlaş",       "cost": 2, "pop": 1, "tech": "baliq"},
	"crop":   {"name": "Ferma quriş",       "cost": 5, "pop": 2, "tech": "dehqon", "imp": "farm"},
	"ore":    {"name": "Kon quriş",         "cost": 5, "pop": 2, "tech": "kon", "imp": "mine"},
}
## Böş katakka quriladigan inşootlar. near = yonida bölişi kerak qurilma, per = har biri uçun aholi
const BUILD := {
	"lumber":    {"name": "Yoğoç kulbasi",  "cost": 3, "pop": 1, "tech": "ormon",      "terrain": "forest"},
	"port":      {"name": "Port",           "cost": 5, "pop": 1, "tech": "baliq",      "terrain": "shallow"},
	"fishfarm":  {"name": "Baliq fermasi",  "cost": 5, "pop": 2, "tech": "baliqferma", "terrain": "shallow"},
	"windmill":  {"name": "Tegirmon",       "cost": 5, "pop": 0, "tech": "tegirmon",   "terrain": "field", "near": "farm"},
	"sawmill":   {"name": "Duradgorxona",   "cost": 5, "pop": 0, "tech": "duradgor",   "terrain": "field", "near": "lumber"},
	"pasture":   {"name": "Yaylov",         "cost": 4, "pop": 1, "tech": "yaylov",     "terrain": "field"},
	"quarry":    {"name": "Karyer",         "cost": 4, "pop": 1, "tech": "tosh",       "terrain": "mountain"},
	"road":      {"name": "Yöl",            "cost": 2, "pop": 0, "tech": "yol",        "terrain": "land"},
}
const IMP_NAMES := {"farm": "Ferma", "mine": "Kon", "lumber": "Yoğoç kulbasi", "port": "Port", "windmill": "Tegirmon",
	"fishfarm": "Baliq fermasi", "sawmill": "Duradgorxona", "pasture": "Yaylov", "quarry": "Karyer"}

const MASTERY_COST := 11

func tribe_name(key: String) -> String:
	return TRIBES[key]["name"]

## 0 = ildiz, 1 = şoxning birinçi, 2 = şoxning ikkinçi bosqiçi
func tech_tier(key: String) -> int:
	for p in PATHS:
		if p["root"] == key:
			return 0
		for br in ["a", "b"]:
			var i: int = p[br].find(key)
			if i >= 0:
				return i + 1
	return 0

func tech_path(key: String) -> Dictionary:
	for p in PATHS:
		if p["root"] == key or key in p["a"] or key in p["b"]:
			return p
	return {}

## Bu texnologiyadan oldin kerak bölgan texnologiya ("" = yöq)
func tech_prereq(key: String) -> String:
	for p in PATHS:
		if p["root"] == key:
			return ""
		for br in ["a", "b"]:
			var i: int = p[br].find(key)
			if i == 0:
				return p["root"]
			if i == 1:
				return p[br][0]
	return ""

## Bu texnologiya oçadigan unitlar
func units_of_tech(key: String) -> Array:
	var out := []
	for u in UNITS:
		if UNITS[u].get("tech", "") == key and UNITS[u].get("kind", "") != "guardian" and not UNITS[u].has("tribe"):
			out.append(u)
	return out
