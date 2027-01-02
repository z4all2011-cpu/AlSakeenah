# Al-Sakeenah Group Khatmah Worker (Cloudflare Workers + D1)

خلفية مجانية وخفيفة لميزة **الختمة الجماعية** في تطبيق «السكينة - تلاوات قرآنية» بدون تسجيل دخول.

## Endpoints
- `GET /api/health` — فحص جاهزية الخادم.
- `POST /api/khatmah` — إنشاء ختمة جماعية جديدة (30 جزءاً أو 60 حزباً) وإصدار كود دعوة من 6 خانات.
- `GET /api/khatmah/:code` — جلب حالة الختمة والأجزاء ونسبة الإنجاز.
- `POST /api/khatmah/:code/parts/:num/claim` — حجز جزء بشكل ذرّي يمنع تضارب الحجز (`409 Conflict`).
- `POST /api/khatmah/:code/parts/:num/complete` — تعليم الجزء كمكتمل (لصاحب الجزء أو منشئ الختمة).
- `POST /api/khatmah/:code/parts/:num/release` — إلغاء حجز الجزء وإعادته للمتاح (لصاحب الحجز أو منشئ الختمة).
- `GET /k/:code` — صفحة دعوة ويب عربية (RTL) للواتساب مع فتح التطبيق (`alsakeenah://khatmah/:code`) ونسخ الكود وتحميل التطبيق.

## النشر
```bash
npx wrangler login
npx wrangler d1 create alsakeenah-khatmah-db
# ضع database_id الناتج في wrangler.toml
npx wrangler d1 execute alsakeenah-khatmah-db --remote --file=schema.sql
npx wrangler deploy
```
