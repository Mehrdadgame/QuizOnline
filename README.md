# کوییز آنلاین (Quiz Online)

یک بازی **کوییز استراتژیک نوبتی هم‌زمان** دو‌نفره. دو بازیکن در هر دور هم‌زمان به یک
سؤال پاسخ می‌دهند، با مهارت‌ها به هم ضربه می‌زنند و امتیاز/جان (HP) می‌گیرند.

- **Frontend:** Defold (Lua) — فقط UI، انیمیشن و ارسال ورودی. هیچ منطق/امتیازی محلی محاسبه نمی‌شود.
- **Realtime backend:** Colyseus (TypeScript) — منبع حقیقت: matchmaking، state machine، تایمر، امتیاز، آسیب، مهارت‌ها (پوشه‌ی `server/`).
- **Live backend:** Rastar SDK — ثبت‌نام، پروفایل، لیدربورد، کارنسی، انرژی، فروشگاه، ماموریت‌ها، استریک، دوستان، کلن و... (پوشه‌ی `rastar/`).

## معماری

```
Defold client (Lua)                         Colyseus server (TS)
  ui.gui_script ─ screen manager              QuizRoom (clock-driven FSM)
    screens/*  (splash, login, hub,             WAITING → SHOW_QUESTION →
      matchmaking, game, result,                ANSWER → RESOLUTION → GAME_OVER
      leaderboard, shop, profile,             schema: QuizState / Player
      tasks, social)                          ws://localhost:2567  room "quiz"
    modules/net.lua  ───────────────────────►  (colyseus-defold schema sync)
    modules/rastar_service.lua ─────────────►  Rastar REST (baziche backend)
```

State machine: `WAITING_FOR_PLAYERS → SHOW_QUESTION → ANSWER_PHASE → RESOLUTION_PHASE → … → GAME_OVER`.

## اجرا

### ۱) سرور realtime (لازم برای بخش بازی)
```bash
cd server
npm install
npm start            # ws://localhost:2567  ·  monitor: http://localhost:2567/colyseus
```
تست بدون Defold (یک مسابقه‌ی کامل با ربات):
```bash
npm install colyseus.js
node test/client.js
```

### ۲) کلاینت Defold
پروژه را در **ویرایشگر Defold** باز کن و **Project ▸ Build** (یا `Ctrl+B`).
> ⚠️ این پروژه از افزونه‌ی native `extension-websocket` استفاده می‌کند، پس اولین build به
> سرور build ابری Defold نیاز دارد (داخل ویرایشگر با حساب لاگین‌شده انجام می‌شود).
> وابستگی‌ها از قبل در `game.project` تنظیم و دانلود شده‌اند (colyseus-defold 0.17.4 +
> extension-websocket 4.2.1). اگر لازم شد: *Project ▸ Fetch Libraries*.

برای تست تک‌نفره روی «تمرین با ربات» بزن؛ سرور بعد از چند ثانیه (یا با دکمه‌ی «بازی با
ربات») یک حریف ربات می‌سازد. برای PvP، دو نمونه از بازی را هم‌زمان اجرا کن.

## پیکربندی Rastar

کلیدهای مخصوص بازی در [`modules/config.lua`](modules/config.lua) با مقدار placeholder
گذاشته شده‌اند — از پنل ادمین Rastar پرشان کن:

| کلید | توضیح |
|---|---|
| `game_id` | UUID بازی برای `send-score`/`send-result` |
| `leaderboard_key` | کلید بورد (پیش‌فرض `weekly_Leaderboard`) |
| `currency_key` | کلید کارنسی (پیش‌فرض `coin`) |
| `energy_key` | کلید انرژی (پیش‌فرض `energy`) |

تا وقتی کلیدها واقعی نشده‌اند، فراخوانی‌های Rastar **gracefully** رد می‌شوند (لاگ + ادامه)
و بخش realtime مستقل از آن کار می‌کند.

## استفاده از Rastar SDK در بازی

تمام لایه در [`modules/rastar_service.lua`](modules/rastar_service.lua) است و این
زیرسیستم‌ها را پوشش می‌دهد: auth/device-login، profile، **currency**، **energy**،
**leaderboard + register_score + events**، avatars، shops، tasks، streaks (جایزه روزانه)،
chance-game (گردونه)، friends، clans، gifts، prizes، user-data، global-variables.
سطح کامل API (۲۲۳ تابع) هم با `rastar_service.api` در دسترس است.

## ساختار

```
server/          سرور Colyseus (TypeScript) + تست
  src/index.ts, src/rooms/QuizRoom.ts, src/rooms/schema/*, src/data/questions.ts
modules/         config, theme, ui, events, device, protocol, net, rastar_service, screen
screens/         splash, login, hub, matchmaking, game, result, leaderboard, shop, profile, tasks, social
assets/          ui.atlas + PNGها (gen_assets.py) + fonts/*.font
rastar/          Rastar SDK (rastar.lua, api.lua, farsi.lua, fonts/)
main/            main.collection, ui.go, ui.gui, ui.gui_script
```
