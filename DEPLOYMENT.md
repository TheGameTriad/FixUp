# FixUp Deployment Notes

This project is now local-first and no longer assumes Google Cloud Run.

## Services
- `server`: Express + MongoDB Atlas + Socket.IO
- `ai`: FastAPI + Whisper + OpenRouter + Edge TTS
- `mobile`: Flutter Android client

## Required environment variables

### `server/.env`
- `PORT=3000`
- `MONGODB_URI=<atlas-uri-with-fixupDB>`
- `JWT_SECRET=<strong-random-secret>`
- `AI_API_URL=http://127.0.0.1:8000`

### `ai/.env`
- `OPENROUTER_API_KEY=<openrouter-key>`
- `WHISPER_LANGUAGE=ur`

### `mobile/.env`
- `API_BASE_URL=http://127.0.0.1:3000/api`
- `SOCKET_BASE_URL=http://127.0.0.1:3000`
- `AI_BASE_URL=http://127.0.0.1:8000`
- `MAPBOX_ACCESS_TOKEN=<mapbox-token>` (optional)

## Local development
Direct process mode:
```bash
cd "server" && npm run dev
cd "ai" && uvicorn api:app --reload --host 127.0.0.1 --port 8000
cd "mobile" && flutter run
```

Docker mode:
```bash
docker compose up --build
```

## Physical Android device
Use USB debugging plus port reverse:
```bash
adb reverse tcp:3000 tcp:3000
adb reverse tcp:8000 tcp:8000
```

Then run Flutter with the local `.env`.

## Portable hosting
If you later move to Railway, Render, or another platform:
- deploy `server` and `ai` as two separate services
- keep `MONGODB_URI` on Atlas
- point `AI_API_URL` in the server service at the deployed AI service
- update the Flutter `.env` to the deployed API/socket base URL

The only Google key is optional, for the map preview on the web:
- `NEXT_PUBLIC_GOOGLE_MAPS_API_KEY`

