# attendance-system-mobile

Attendance — xodimlar uchun mobil ilova (Flutter, avval Android).
Xodim selfi va GPS orqali "Keldim" / "Ketdim" qiladi, o'z davomat tarixini ko'radi.

## Holat

Kod hali yo'q — ilova keyin quriladi.

## Rejalashtirilgan stek

Flutter, `camera`, `google_mlkit_face_detection`, `geolocator`, `dio`, `flutter_riverpod`, `go_router`, `flutter_secure_storage`.

## Tarqatish

Pilot davrida ilova APK fayl orqali tarqatiladi; keyin Play Market (va iOS uchun App Store).

## Bog'liq repolar

- Backend (API): `attendance-system-backend`
- Web panel: `attendance-system-frontend`

## Yo'l xaritasi

Butun tizim bo'yicha (backend, web panel, mobil ilova):

- ✅ **Poydevor** — Django API skeleti, yuz servisi, Docker, CI
- 🟡 **MVP** — ✅ ma'lumotlar modeli va admin · ⬜ yuzni tanish servisi · ⬜ check-in / check-out API · ⬜ mobil ilova · ⬜ bitta filialda pilot
- ⬜ **Ishonchlilik** — rasm bilan aldashdan himoya (liveness), yuk testi, xatolarni kuzatish
- ⬜ **Boshqaruv paneli** — HR va rahbarlar uchun web panel
- ⬜ **Avtomatlashtirish** — kelmaganlarni avtomatik belgilash, oylik Excel tabel, Telegram xabarlari
