# FixUp web app

The Next.js web app for clients, handymen and admins. See the [main README](../README.md) for the full project setup.

Copy `.env.example` to `.env`, then:

```bash
npm install
npm run dev -- -p 3001
```

Open `http://localhost:3001`. The backend must be running on port 3000.

`npm run build` creates a static site in `dist/`, which the backend serves.

| Folder | Contents |
|---|---|
| `src/app/` | Pages: sign-in, dashboard and admin panel |
| `src/components/` | Shared interface components |
| `src/hooks/` | Socket.IO connection |
| `src/lib/api.js` | Calls to the backend |
