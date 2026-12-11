# SmartSpend

**Senior Capstone Project (CSC 59866-67), Spring and Fall 2026**

Developed by Angus Chen, Xinhang Yang, Abdur Khan, and Christopher Barbosa.

---

SmartSpend is a personal finance management application designed to give users a clear and complete picture of their financial health. Rather than juggling multiple banking apps or spreadsheets, SmartSpend lets you connect all your bank accounts in one place, automatically syncs your transactions, and surfaces the insights that actually matter. Whether you want to know where your money is going each month, spot subscriptions you forgot about, or get a forward-looking view of your spending habits, SmartSpend brings it all together in a single, easy-to-navigate dashboard.

---

# Features

**Multi-Account Overview**
Connect multiple bank accounts through Plaid and view all your balances and recent activity from a single dashboard. Accounts are synced automatically so your data is always up to date.

**Transaction Tracking and Categorization**
Every transaction is pulled in from your connected accounts and automatically assigned a category — groceries, dining, transport, and more. Categories are assigned with a confidence score, and low-confidence items are surfaced for your review. When you correct a categorization the app learns from it, storing your preferences so future transactions are categorized consistently.

**Budget Management**
Set spending limits for each category and track your progress over a month, a year, or all time. Budget cards show you exactly how much you have left and flag categories where you are approaching or over your limit.

**Subscription Detection**
SmartSpend scans your transaction history and automatically identifies recurring charges — streaming services, software subscriptions, gym memberships, and anything else that bills on a regular cycle. Every detected subscription is listed with its amount, frequency, and next charge date.

**Cash Flow Analysis**
See a breakdown of your income versus expenses across any time period. Trend summaries help you understand whether your financial position is improving or declining month over month.

**Spending Predictions and Budget Suggestions**
SmartSpend forecasts whether you are on track to exceed your budget in any category before the month ends, estimates upcoming subscription costs, and evaluates progress toward savings goals. Budget suggestions are generated automatically based on your actual spending history.

**AI Financial Assistant**
An integrated AI chat assistant lets you ask natural language questions about your finances — things like "how much did I spend on food last month?" or "where can I cut back?". The assistant routes questions through a hybrid engine that combines deterministic lookups against your real transaction data with an LLM for open-ended advice, and cites specific transactions to back up its answers.

---

# Built With

- Flutter
- Python / Flask
- Supabase
- Plaid

---

# Folder Structure

```
src/
├── python/          # Flask backend — API routes, Plaid sync, AI assistant
├── ssdemo_1/        # Flutter frontend — UI, screens, and state management
├── db/              # Database schema and migration scripts
└── scripts/         # Developer convenience scripts
```

---

# Running the App

SmartSpend has two parts: the Flutter app (`ssdemo_1/`) and the Python backend (`python/`). The backend and the Supabase database are already hosted by us, so only the app needs to be built. You need Flutter 3.38 (stable channel, Dart 3.10) and Chrome.

## 1. Build and run the app

The submission includes `ssdemo_1/.env`, which points the app at our hosted backend and database. Keep it in `ssdemo_1/`.

```bash
cd ssdemo_1
flutter pub get
flutter build web                 # compile only; output in ssdemo_1/build/web
flutter run -d chrome             # compile and open the app in Chrome
```

Sign up in the app, then link a bank from Wallet. The hosted backend sleeps when idle, so the first request after a while can take up to a minute.

The app also builds for Android, iOS and macOS (`flutter build apk`, `flutter build ios`, `flutter build macos`).

## 2. If `ssdemo_1/.env` is missing

A copy from GitHub does not have it, because `.env` files are never committed. The build then stops with "No file or variants found for asset: .env". Create it from the example, and fill in the values from a team member to connect to our servers:

```bash
cd ssdemo_1
cp .env.example .env              # Windows: copy .env.example .env
```

## 3. Tests

```bash
cd python
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt pytest
.venv/bin/python -m pytest -q tests
```

```bash
cd ssdemo_1
flutter test
```

GitHub Actions runs the backend tests and `ruff` on every push to `main` and every pull request.

## Settings to keep out of `ssdemo_1/.env`

`ssdemo_1/.env` ships inside the app (on the web anyone can download it), so it only holds values the app needs anyway: the Supabase URL and anon key, the backend URL and its API key. Never put a password in it. To sign a test account in automatically while debugging, pass it at launch instead; the app refuses to start if `AUTO_LOGIN_EMAIL` or `AUTO_LOGIN_PASSWORD` is set in `.env`:

```bash
flutter run --dart-define=AUTO_LOGIN_EMAIL=you@example.com --dart-define=AUTO_LOGIN_PASSWORD=...
```

## Browser push notifications (Chrome)

Browser notifications are opt-in. The user enables them from **Wallet → Settings → Browser notifications**; Chrome asks for permission only after that click. Push delivery requires the database migration, VAPID keys on the backend, a running/deployed HTTPS site, and the monthly scheduler described below.

1. Apply `db/migrations/019_browser_push_notifications.sql` in the Supabase SQL Editor. It creates `push_subscriptions` (one private endpoint per browser/device) and `notification_deliveries` (a server-only queue that prevents duplicate notifications). These are tables, not columns on `users`, because a user can enable more than one browser/device.
2. From the repository root, generate a VAPID key pair:

   ```powershell
   cd python
   .venv\Scripts\python scripts\generate_vapid_keys.py   # macOS/Linux: .venv/bin/python scripts/generate_vapid_keys.py
   ```

   Copy the three printed settings into **`python/.env` only**. Replace the sample contact address with a real team contact. Never put the VAPID private key in `ssdemo_1/.env`, Flutter assets, source control, or a browser build. For production, configure these as backend-host environment variables instead.
3. Restart the backend. `GET /api/push/config` returns the public VAPID key only to a signed-in app; the private key is used only by the backend.
4. Run the web app at a stable local origin such as `http://localhost:53000`, sign in, and enable Browser notifications in Settings. `localhost` is treated as a secure context by Chrome. Allow notifications for that origin in Chrome.
5. To send monthly reports in production, create a **Render Cron Job** using the same backend environment variables and Python dependencies. Use working directory `python`, command `python scripts/send_monthly_reports.py`, and schedule `0 * * * *` (hourly, UTC). The script sends the previous month’s report once at 9 AM America/New_York on the first of the month and also retries queued push deliveries. It does nothing if VAPID is not configured.

Budget alerts are queued after the backend recomputes budget insights. Subscription review and low-confidence or uncategorized transaction review notifications are queued after transaction sync. Each event is deduplicated and sent once per browser subscription. Notification text intentionally avoids amounts, merchant names, and other financial details because browser notifications can appear on a lock screen. Clicking a notification opens the relevant app tab; monthly reports open Cash Flow at the report month.

For production, serve the Flutter web build over HTTPS and configure the backend CORS origin to the exact deployed web origin. Push subscriptions and queued notifications are protected by database RLS and are accessible only to the backend’s Supabase service-role key. The frontend still uses the Supabase publishable key.
