# attendance-system-mobile

Attendance — xodimlar uchun mobil ilova (Flutter, hozircha Android).
Xodim selfi va GPS orqali "Keldim" / "Ketdim" qiladi, o'z davomat tarixini ko'radi.

## Imkoniyatlar

- Telefon raqami + parol bilan kirish (login/parolni menejer beradi).
- Biometrik ma'lumotga rozilik (matn serverdan keladi).
- Yuzni ro'yxatdan o'tkazish: 3 ta rasm, faqat ofis hududida.
- "Keldim" / "Ketdim": faqat old kamera (galereyadan tanlash yo'q), kadrda bitta yuz tekshiriladi,
  rasm siqiladi va EXIF ma'lumoti olib tashlanadi; joylashuv va bir martalik kod bilan yuboriladi.
- Vaqt va sana faqat serverdan — telefon soatini o'zgartirish natijaga ta'sir qilmaydi.
- Natija va xato sabablari o'zbekcha; davomat tarixi.

## Stek

Flutter, `flutter_riverpod`, `go_router`, `dio`, `flutter_secure_storage`, `camera`, `google_mlkit_face_detection`,
`geolocator`, `permission_handler`, `flutter_image_compress`, `intl`.

## Ishga tushirish (ishlab chiqish)

Backend lokal ishlab turishi kerak (`attendance-system-backend`, `docker compose up`).

```bash
flutter pub get

# Android emulyator (kompyuterdagi backend = 10.0.2.2):
flutter run --dart-define=BASE_URL=http://10.0.2.2:8000

# Haqiqiy telefon (telefon va kompyuter bitta Wi-Fi'da; IP — kompyuterning lokal manzili):
flutter run --dart-define=BASE_URL=http://192.168.1.10:8000
```

- Backend `.env` da `DJANGO_ALLOWED_HOSTS` ga kompyuter IP'si qo'shilishi kerak.
- Windows Firewall'da 8000-port lokal tarmoq uchun ochiq bo'lishi kerak.
- `http://` faqat debug build'da ruxsat etilgan; release faqat HTTPS bilan ishlaydi.
- Sinov uchun Django admin'da o'z joylashuvingiz bilan filial oching — shunda "ofisda" bo'lasiz.

## Tekshiruvlar

```bash
flutter analyze
flutter test
```

## Release APK (pilot uchun tarqatish)

1. Imzolash kalitini **bir marta** yarating (parollarni xavfsiz saqlang):
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. `android/key.properties` yarating (git'ga tushmaydi):
   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=C:/yo'l/upload-keystore.jks
   ```
3. Har yangi versiyada `pubspec.yaml` dagi `version: 1.0.0+N` — `+N` ni oshiring
   (aks holda yangi APK eski ilova ustidan o'rnatilmaydi).
4. Build — server manzili `.env.*` dan olinadi. Bu fayllar git'da yo'q — namunadan nusxa oling
   (`APP_ENV`: `prod` yoki `local`):
   ```bash
   cp .env.example .env.prod     # BASE_URL — prod server
   cp .env.example .env.local    # BASE_URL — lokal backend, APP_ENV=local
   ```
   ```bash
   flutter build apk --release --dart-define-from-file=.env.prod    # Attendance
   flutter build apk --release --dart-define-from-file=.env.local   # Attendance (local)
   ```
   Natija: `build/app/outputs/flutter-apk/app-release.apk` (har build ustidan yozadi — keyingisidan oldin ko'chirib oling).
   `APP_ENV=local` bo'lsa paket nomiga `.local` qo'shiladi — ikkala ilova bitta telefonda yonma-yon turadi.
   `.env.*` qiymatlari APK ichiga tushadi — u yerga faqat ochiq qiymatlar (URL) yoziladi, kalit/token emas.

> ⚠️ **Kalitni yo'qotmang.** `upload-keystore.jks` va parollarni kamida 2 joyda (kompyuterdan tashqarida) saqlang.
> Kalit yo'qolsa ilovaga yangilanish chiqarib bo'lmaydi — hamma xodim ilovani o'chirib qayta o'rnatishi kerak bo'ladi.
> Keyin Play Market'ga ham aynan shu kalit bilan chiqiladi.

## Xodim uchun o'rnatish yo'riqnomasi

1. Menejer yuborgan `app-release.apk` faylni telefonga yuklab oling.
2. Faylni oching. "Noma'lum manbalardan o'rnatish" so'ralsa — shu ilova (brauzer yoki Telegram) uchun ruxsat bering.
3. "O'rnatish" ni bosing.
4. Ilovani oching, menejer bergan telefon raqami va parol bilan kiring.
5. Kamera va joylashuvga ruxsat bering.
6. Rozilik matnini o'qib, "Roziman" ni bosing.
7. Ofisda turib yuzingizni ro'yxatdan o'tkazing (3 ta rasm).

## Bog'liq repolar

- Backend (API): `attendance-system-backend`
- Web panel: `attendance-system-frontend`

## Yo'l xaritasi

Butun tizim bo'yicha (backend, web panel, mobil ilova):

- ✅ **Poydevor** — Django API skeleti, yuz servisi, Docker, CI
- 🟡 **MVP** — ✅ ma'lumotlar modeli va admin · ✅ yuzni tanish servisi · ✅ check-in / check-out API · ✅ mobil ilova · ⬜ bitta filialda pilot
- ⬜ **Ishonchlilik** — rasm bilan aldashdan himoya (liveness), yuk testi, xatolarni kuzatish
- ⬜ **Boshqaruv paneli** — HR va rahbarlar uchun web panel
- ✅ **Undiruvchilar davomati** — ofisdan tashqarida Keldim/Ketdim (shartnoma raqami bilan), panelda tekshiruvchi tasdig'i · ⬜ Telegram xabarlari
- ⬜ **Avtomatlashtirish** — kelmaganlarni avtomatik belgilash, oylik Excel tabel, Telegram xabarlari
