<p align="center">
  <img src="docs/images/banner.png" alt="FixUp: say what's broken, get offers from local handymen" width="100%">
</p>

<p align="center">
  <b>An AI-assisted marketplace that connects people in Pakistan with local handymen.</b><br>
  Final Year Project
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Mobile-Flutter-02569B?logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Web-Next.js%2016-000000?logo=nextdotjs&logoColor=white" alt="Next.js 16">
  <img src="https://img.shields.io/badge/API-Express-339933?logo=nodedotjs&logoColor=white" alt="Express">
  <img src="https://img.shields.io/badge/AI-FastAPI-009688?logo=fastapi&logoColor=white" alt="FastAPI">
  <img src="https://img.shields.io/badge/Database-MongoDB-47A248?logo=mongodb&logoColor=white" alt="MongoDB">
</p>

## What is FixUp?

When a pipe bursts, you shouldn't need to know who to call, or even how to write a job post. With FixUp, a client describes the problem by voice or text in **English, Urdu or Roman Urdu**. The app works out which trade is needed, writes a short Urdu summary and reads it aloud, then sends the job to handymen in that trade. They reply with offers, and the client picks one.

The trades covered are **plumber, electrician, carpenter, painter and AC technician**.

| Clients | Handymen | Admins |
|---|---|---|
| Post jobs by voice or text | See only jobs in their own trade | View and remove accounts |
| Compare offers by price, time and rating | Read or listen to an Urdu job summary | Moderate reviews |
| Track, complete and review jobs | Send offers and get live updates | Monitor the AI's performance (mobile) |

One person can hold both a client and a handyman profile and switch between them. A support chatbot answers questions in English and Roman Urdu.

## Screenshots

These show the web app with sample data.

| Welcome | Handyman dashboard |
|---|---|
| ![FixUp welcome screen](docs/images/landing.png) | ![Handyman dashboard with rating, reviews and shortcuts](docs/images/handyman-dashboard.png) |

![Available jobs with Urdu summaries, client ratings and Apply buttons](docs/images/handyman-jobs.png)

## How it works

### From problem to finished job

1. **Describe.** The client speaks or types, for example *"kitchen ka pipe leak ho raha hai"*.
2. **Understand.** The AI service picks a trade and creates an Urdu summary with audio.
3. **Post.** The client confirms, and connected handymen in that trade are notified instantly.
4. **Offer.** Handymen send a price, a time estimate and an optional message.
5. **Accept.** The client accepts one offer. The job is assigned and the other offers are rejected.
6. **Review.** The job is marked complete, and both sides can review each other.

An open job that receives no offers is removed after 20 minutes.

### Architecture

```mermaid
flowchart LR
    M["Mobile app<br/>Flutter"] -->|"REST + Socket.IO"| S["Backend<br/>Express"]
    W["Web app<br/>Next.js"] -->|"REST + Socket.IO"| S
    W -->|"voice / text"| A["AI service<br/>FastAPI"]
    S -->|"voice / text / chat"| A
    S --> DB[("MongoDB")]
    A --> O["DeepSeek<br/>via OpenRouter"]
    A --> P[("Pinecone")]
    A --> T["Edge TTS"]
```

### The AI pipeline

```mermaid
flowchart TD
    V["Voice"] --> WH["Whisper transcription"] --> Q
    X["Text"] --> Q{"Enough detail?"}
    Q -->|No| R["Ask for more detail"]
    Q -->|Yes| I{"Repair intent found?"}
    I -->|Yes| L["Local classifier"]
    I -->|No| D["DeepSeek classifies"]
    L --> C{"Confident enough?"}
    C -->|Yes| U["Urdu summary"]
    C -->|No| D
    D -->|Valid job| U
    D -->|Unclear or not a repair| R
    U --> T["Urdu speech"]
```

- **Local first.** A multilingual sentence-transformer (70% of the score) and keyword rules (30%) classify clear requests without asking the language model to choose the trade.
- **Adaptive threshold.** The confidence needed shifts with message length, language and keyword strength. Anything below it goes to DeepSeek.
- **Human review.** When DeepSeek disagrees with a confident local result, the case is queued for review. Confirmed answers can be used to retrain the classifier.
- **Support chatbot.** It retrieves relevant help content from Pinecone and answers only from that content.

> Some function and field names still say `gemini`. The model in use is DeepSeek, through OpenRouter.

## Tech stack

| Part | Built with |
|---|---|
| Mobile | Flutter, Provider, Socket.IO, speech-to-text, Mapbox |
| Web | Next.js 16, React 19, Tailwind CSS 4, Radix UI |
| Backend | Node.js, Express, Mongoose, Socket.IO, JWT |
| AI | FastAPI, faster-whisper, sentence-transformers, OpenRouter, Pinecone, Edge TTS |
| Data | MongoDB (app data), SQLite (AI analytics and review queue) |

## Project structure

```text
FixUp/
├── mobile/        Flutter app for clients, handymen and admins
├── client/        Next.js web app and admin panel
├── server/        Express API and real-time events
├── ai/            FastAPI service: speech, classification, chatbot
├── docs/images/   README images
└── render.yaml    Render deployment config
```

## Getting started

You'll need:

- Node.js 20.9 or newer
- Python 3.11
- Flutter with Dart 3.10.8 or newer (mobile only)
- A MongoDB database
- An [OpenRouter](https://openrouter.ai/) API key
- A [Pinecone](https://www.pinecone.io/) API key (chatbot only)

```bash
git clone https://github.com/TheGameTriad/FixUp.git
cd FixUp
```

Copy each `.env.example` to `.env` in the same folder, then fill in your values as described [below](#environment-variables). Run each service in its own terminal, starting from the project root.

### 1. Backend: `http://localhost:3000`

```bash
cd server
npm install
npm run dev
```

### 2. AI service: `http://localhost:8000`

```bash
cd ai
pip install -r requirements.txt
python -m uvicorn api:app --reload --host 127.0.0.1 --port 8000
```

The first start downloads the speech and language models. Open `http://localhost:8000/docs` for the interactive API reference.

### 3. Web app: `http://localhost:3001`

```bash
cd client
npm install
npm run dev -- -p 3001
```

Use port 3001, because the backend already uses Next.js's default port, 3000.

### 4. Mobile app

For an Android phone connected by USB, forward the ports first:

```bash
adb reverse tcp:3000 tcp:3000
adb reverse tcp:8000 tcp:8000
```

```bash
cd mobile
flutter pub get
flutter run
```

For an emulator or a phone on Wi-Fi, use the alternative URLs in `mobile/.env.example`.

### Backend and AI with Docker

Instead of steps 1 and 2, with `server/.env` and `ai/.env` in place:

```bash
docker compose up --build
```

### Demo admin login

FixUp is a showcase project, so it comes with one ready-made admin account:

| Username | Password |
|---|---|
| `admin` | `admin` |

On the web, sign in at `http://localhost:3001/admin/login`. On mobile, use the admin option on the login screen. Change this login in `server/src/API/Controllers/AdminController.js` before hosting the app publicly.

Client and handyman accounts can be created from the sign-up screen.

## Environment variables

| File | Variable | Purpose |
|---|---|---|
| `server/.env` | `MONGODB_URI` | MongoDB connection string |
| | `JWT_SECRET` | Signs login tokens; use a long random value |
| | `AI_API_URL` | AI service URL, `http://127.0.0.1:8000` locally |
| | `PORT` | Backend port, `3000` by default |
| `ai/.env` | `OPENROUTER_API_KEY` | Access to DeepSeek |
| | `PINECONE_API_KEY` | Chatbot search |
| | `WHISPER_LANGUAGE` | Speech language hint, `ur` by default; leave empty to auto-detect |
| `client/.env` | `NEXT_PUBLIC_API_URL` | `http://localhost:3000/api` locally |
| | `NEXT_PUBLIC_SOCKET_URL` | `http://localhost:3000` locally |
| | `NEXT_PUBLIC_AI_API_URL` | `http://localhost:8000` locally |
| | `NEXT_PUBLIC_GOOGLE_MAPS_API_KEY` | Your own key for the map preview on the web (optional) |
| `mobile/.env` | `API_BASE_URL`, `SOCKET_BASE_URL`, `AI_BASE_URL` | Backend and AI URLs |
| | `MAPBOX_ACCESS_TOKEN` | Maps and address lookup on mobile (optional) |

`.env` files are ignored by Git. Never commit real keys, including in `.env.example`. Any `NEXT_PUBLIC_` value is visible in the browser, and the mobile `.env` is bundled into the app, so restrict those map keys in their provider's console.

To use your own chatbot index, update the Pinecone host in `ai/rag.py` and `ai/ingest.py`. The knowledge base files that `ingest.py` loads are not included in this repo.

## More documentation

- [Product and design principles](PRODUCT.md)
- [Deployment notes](DEPLOYMENT.md)
- [Backend](server/README.md), [web app](client/README.md) and [mobile app](mobile/README.md)

## Acknowledgements

FixUp started from the [DIT341 web project template](https://github.com/dit341/group-00-web) from Chalmers.
