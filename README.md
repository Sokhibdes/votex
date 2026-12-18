<p align="center"><img src="docs/logo.png" width="128" alt="Votex"></p>
<h1 align="center">Votex</h1>
<p align="center">Mac uchun oflayn diktovka. Tugmani bosib turing, gapiring, qo'yib yuboring: matn kursor turgan joyga tushadi.<br>
<i>Offline push-to-talk dictation for macOS, built for Uzbek, with Russian and English.</i></p>

<p align="center"><a href="https://github.com/Sokhibdes/votex/releases/latest/download/Votex.zip"><b>⬇ Votex.zip ni yuklab olish</b></a><br>
macOS 14 yoki yangiroq · Apple Silicon (M1 va undan keyingi)</p>

![Bosh sahifa](docs/bosh-sahifa.png)

## Nimalar qila oladi

- **Internetsiz ishlaydi.** Nutq shu Macning o'zida taniladi, hech narsa tashqariga yuborilmaydi. Ovoz yozuvi saqlanmaydi.
- **Tillar:** o'zbekcha (lotin, yangi alifbo, kirill), ruscha, inglizcha. Ikkinchi til uchun alohida tugma belgilash mumkin.
- **Ikki xil yozish:** tugmani bosib turib yoki bir marta bosib qo'yib (qo'lsiz).
- **Lug'at:** noto'g'ri yozilayotgan ism va atamalarni o'rgatasiz.
- **Tayyor matnlar:** qisqa iborani aytasiz, o'rniga butun matn yoziladi.
- **Ilovalar:** har bir dasturga alohida til va uslub (masalan, chatda nuqtasiz, pochtada rasmiy).
- **Matnni tozalash:** “eee”, “hmm” larni olib tashlaydi, “yangi qator” buyrug'ini bajaradi.
- **Ko'rinish:** to'lqin rangi va hajmi, ekran chetidagi nur, yorug' va qorong'i mavzu.
- **⌘K** istalgan sozlamani topadi.

![Ko'rinish](docs/korinish.png)
![Matn sozlamalari](docs/matn.png)

## O'rnatish

1. [Votex.zip](https://github.com/Sokhibdes/votex/releases/latest/download/Votex.zip) ni yuklab oling va oching.
2. `Votex` ni **Applications** papkasiga suring va ishga tushiring.
3. Ilova Apple tomonidan tasdiqlanmagan (notarizatsiya qilinmagan), shuning uchun macOS birinchi safar ochishga ruxsat bermaydi.
   **System Settings → Privacy & Security** ga kiring, pastroqda Votex haqidagi xabar yonidagi **Open Anyway** ni bosing.
   Yoki Terminal'da: `xattr -dr com.apple.quarantine /Applications/Votex.app`
4. Ilova ikkita ruxsat so'raydi: **Microphone** (sizni eshitish uchun) va **Accessibility** (tugmani sezish va matnni qo'yish uchun).

Shundan keyin **o'ng ⌥ Option** ni bosib turib gapiring.

## Koddan yig'ish

Rust (`cargo`) va Xcode buyruq satri vositalari kerak.

```sh
git clone https://github.com/Sokhibdes/votex.git
cd votex
./build.sh        # birinchi safar dvigatel va modellarni yuklab oladi (~80 MB)
open dist/Votex.app
```

- Mikrofonsiz tekshirish: `dist/Votex.app/Contents/MacOS/Votex --file audio.wav --mode uzLatin`
- Sinovlar va sahifalar rasmi: `SNAPSHOT=1 ./build.sh`, keyin
  `dist/Snapshot.app/Contents/MacOS/Votex <papka> <audio.wav> --test` yoki `--pages`
- Logotip: `swift scripts/icon.swift`

Ma'lumotlar: `~/Library/Application Support/Votex` (tarix, lug'at, tayyor matnlar, ilova qoidalari).

## Litsenziya

[GPL-3.0](LICENSE). Nutqni tanish dvigateli va modellar: [TinyASR](https://github.com/dkaraush/tinyasr) (GPL-3.0-or-later),
o'zbek tili modeli [kotib.ai](https://kotib.ai/) bilan hamkorlikda o'qitilgan. Ovozni aniqlash: [Silero VAD](https://github.com/snakers4/silero-vad) (MIT).
