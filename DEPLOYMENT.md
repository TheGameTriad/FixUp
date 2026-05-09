# FixUp Deployment Notes

This project is now local-first and no longer assumes Google Cloud Run.

## Services
- `server`: Express + MongoDB Atlas + Socket.IO
- `AI`: FastAPI + Whisper + Gemini + Edge TTS
- `mobile/fixup_flutter`: Flutter Android client

## Required environment variables

### `server/.env`
- `PORT=3000`
- `MONGODB_URI=<atlas-uri-with-fixupDB>`
- `JWT_SECRET=<strong-random-secret>`
- `AI_API_URL=http://127.0.0.1:8000`

### `AI/.env`
- `GEMINI_API_KEY=<gemini-key>`
- `WHISPER_LANGUAGE=ur`

### `mobile/fixup_flutter/.env`
- `API_BASE_URL=http://127.0.0.1:3000/api`
- `SOCKET_BASE_URL=http://127.0.0.1:3000`
- `AI_BASE_URL=http://127.0.0.1:8000`
- `GOOGLE_MAPS_API_KEY=<maps-key>`

## Local development
Direct process mode:
```bash
cd "server" && npm run dev
cd "AI" && uvicorn api:app --reload --host 127.0.0.1 --port 8000
cd "mobile/fixup_flutter" && flutter run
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
- deploy `server` and `AI` as two separate services
- keep `MONGODB_URI` on Atlas
- point `AI_API_URL` in the server service at the deployed AI service
- update the Flutter `.env` to the deployed API/socket base URL

The only Google-related runtime keys left should be:
- `GEMINI_API_KEY`
- `GOOGLE_MAPS_API_KEY`

