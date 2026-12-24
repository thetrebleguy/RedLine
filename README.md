# RedLine (hirewire)

A student–mentor CV review and real-time chat app built as part of my university incubation program. Students upload a PDF resume, browse available experts, submit it for review, and chat in real time with in-app PDF preview and push notifications.

## Stack

- **Frontend:** Flutter (`frondend-app/`), `web_socket_channel`, `firebase_messaging`, `file_picker`, `syncfusion_flutter_pdfviewer`
- **Backend:** Go + Gin (`backend-go/`), Gorilla WebSocket, PostgreSQL (Supabase), Supabase Storage, Firebase Admin SDK

## Project Structure

```text
backend-go/       Go API server, WebSocket handler, Supabase & FCM integration
frondend-app/     Flutter mobile/web client (UI screens, services, theme colors)
```

## Running Locally

These files are gitignored and need to be provided locally:

- `backend-go/.env` with `DB_CONN_STR`, `SUPABASE_URL`, `SUPABASE_KEY`, and `TARGET_DEVICE_TOKEN`
- `backend-go/serviceAccountKey.json` (Firebase Admin service account)
- `frondend-app/android/app/google-services.json` (Firebase Android config)
- `frondend-app/lib/utils/constants.dart` (API/WebSocket base URL pointing to your backend IP)

### Backend

```bash
cd backend-go
go run .
```

Runs on `:8080` (`GET /ping` returns `{"status":"Backend is up"}`).

### Frontend

```bash
cd frondend-app
flutter pub get
flutter run
```

## Known Limitations

- `SocketService` connects with `user_id` while `/ws` currently requires `room_id`.
- Push notifications currently target a single `TARGET_DEVICE_TOKEN` env var instead of per-user tokens.
- `frondend-app/` folder name typo (kept as-is for now to avoid breaking local paths).
