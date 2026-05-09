# FixUp — Project Root

All components live here. Run each service from its subfolder.

```
D:\FixupProject\
├── mobile/    Flutter app (Android)
├── ai/        Python AI service (FastAPI + Whisper + Gemini)
├── server/    Node.js backend (Express + MongoDB)
├── client/    Next.js admin panel
├── docker-compose.yml
└── package.json   (npm run dev — starts server + client together)
```

## Running each service

### Backend (Node.js)
```
cd server
npm install        # first time only
npm start          # or: node app.js
```
Runs on **http://localhost:3000**

### AI service (Python)
```
cd ai
pip install -r requirements.txt   # first time only
uvicorn api:app --host 0.0.0.0 --port 8000 --reload
```
Runs on **http://localhost:8000**

### Admin panel (Next.js)
```
cd client
npm install        # first time only
npm run dev
```
Runs on **http://localhost:3001** (or configured port)

### Flutter mobile app
```
cd mobile
flutter pub get    # first time only
flutter run
```

## Environment files
| File | Purpose |
|------|---------|
| `server/.env` | MongoDB URI, JWT secret, AI service URL |
| `ai/.env` | Gemini API key, Whisper language |
| `mobile/.env` | API base URLs, Mapbox access token |
| `client/.env` | API base URL for admin panel |
