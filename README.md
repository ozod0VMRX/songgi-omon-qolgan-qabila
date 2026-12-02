# Sönggi Omon Qolgan Qabila

**Turkiy qabilalar haqidagi navbatma-navbat yuriladigan 3D strategiya o'yini.** O'yin Godot 4 dvigatelida yaratilgan.

Qabilangizni tanlang, olti burchakli kataklardan iborat xaritani o'rganing, shaharlar quring va texnologiyalarni oching. Raqiblaringizdan ustun keling va **so'nggi omon qolgan qabila** bo'ling!

**Versiya:** 0.4.2  ·  **Muallif:** Ozodov Xudoyshukur

---

## ⬇️ O'ynash uchun yuklab olish

Tayyor o'yinni **[Releases](../../releases/latest)** bo'limidan yuklab oling:

| Tizim | Fayl | Ishga tushirish |
|---|---|---|
| **Linux** | `SonggiOmonQolganQabila_0.4.2_Linux.tar.gz` | Arxivni oching va `SonggiOmonQolganQabila.x86_64` faylini ishga tushiring |
| **Windows** | `SonggiOmonQolganQabila_0.4.2_Windows.zip` | Arxivni oching va `SonggiOmonQolganQabila.exe` faylini ishga tushiring |

Linux'da terminal orqali:

```bash
mkdir -p ~/Oyinlar/SOQQ
tar -xzf SonggiOmonQolganQabila_0.4.2_Linux.tar.gz -C ~/Oyinlar/SOQQ
~/Oyinlar/SOQQ/SonggiOmonQolganQabila.x86_64
```

## 🎮 O'yin haqida

- **11 ta tarixiy qabila:** Ming, Barlos, Qo'ng'irot, Mang'it, Qipchoq, Qoraqalpoq, Qirg'iz, Uyg'ur, O'g'uz, Saxa va Tatar. Har birining o'z boshlang'ich texnologiyasi, maxsus jangchisi, afsonaviy himoyachisi (Humo qushi, Boychibor, Tulpor, Ajdaho, Ko'k bo'ri...) va tarixiy shaharlari bor. Tarixiy ma'lumotlar o'yin ichida ko'rsatiladi.
- **Olti burchakli kataklardan iborat 3D xarita:** u har safar tasodifiy yaratiladi va unda dengiz, tog'lar, o'rmonlar va resurslar bo'ladi. Ochilmagan joylar bulut bilan qoplangan.
- **Jangchilar:** jangchi, kamonchi, otliq, nayzachi, qilichboz, to'p, shuningdek, qayiq va jang kemalari.
- **Texnologiyalar daraxti:** otchilik, dehqonchilik, temirchilik, kemasozlik, porox, rasadxona va boshqalar.
- **Qurilishlar:** ferma, kon, tegirmon, port, yaylov va yo'llar.
- **Sun'iy intellekt (AI)** raqiblari.
- **Mahalliy tarmoq (LAN) orqali ko'p o'yinchili rejim:** bir Wi-Fi tarmog'idagi do'stlaringiz bilan o'ynash mumkin, o'yinlar avtomatik topiladi.

## 🛠 Manba koddan ishga tushirish

1. [Godot 4.3](https://godotengine.org/download) yoki undan yangi versiyasini yuklab oling.
2. Godot'da **Import** tugmasini bosib, shu papkadagi `project.godot` faylini tanlang.
3. **F5** tugmasini bosing.

Tayyor fayl yasash uchun **Project → Export** menyusidan foydalaning. Unda Windows va Linux uchun sozlamalar tayyor turibdi.

## 📁 Tuzilishi

| Papka / fayl | Vazifasi |
|---|---|
| `scripts/main.gd` | Menyular, interfeys va o'yin jarayoni |
| `scripts/game_state.gd` | O'yin qoidalari: xarita yaratish, yurishlar, janglar va g'alaba |
| `scripts/world_view.gd` | 3D xarita, kamera va animatsiyalar |
| `scripts/data.gd` | Qabilalar, jangchilar, texnologiyalar va joy turlari |
| `scripts/ai.gd` | Raqiblarning sun'iy intellekti |
| `scripts/net.gd` | Tarmoq: o'yin yaratish, ulanish va LAN'da qidirish |
| `shaders/` | Suv, bulut va daraxtlarning tebranish effektlari |
| `assets/` | 3D modellar, ovozlar va musiqa |

## 🌐 Tarmoq

O'yin `47700` (o'yin) va `47701` (o'yinlarni qidirish, UDP) portlaridan foydalanadi. Barcha o'yinchilarda o'yinning **bir xil versiyasi** bo'lishi kerak.

## 🙏 Mualliflar va litsenziyalar

Barcha 3D modellar, ovozlar va musiqa **CC0** (bepul, erkin) litsenziyasida:

- **3D modellar:** KayKit Medieval Hexagon Pack, KayKit Adventurers — Kay Lousberg · Farm Animals, Animal Pack Vol.2, Animated Monster Pack — Quaternius · Pirate Kit — Kenney
- **Ovozlar:** RPG Sound Effects — Kenney · Sword / Sword Clash — StarNinjas (OpenGameArt)
- **Musiqa:** Desert Loop — iamoneabe (OpenGameArt)

Batafsil ma'lumot `CREDITS.txt` faylida.
