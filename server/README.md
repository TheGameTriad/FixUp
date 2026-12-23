# FixUp backend

The Express API: accounts, jobs, offers, reviews, admin tools and real-time updates. It also passes AI requests on to the AI service. See the [main README](../README.md) for the full project setup.

Copy `.env.example` to `.env`, add your MongoDB connection string, then:

```bash
npm install
npm run dev
```

The API runs at `http://localhost:3000/api`. `GET /api/health` checks that it's up.

| Path | Contents |
|---|---|
| `app.js` | Startup, routes and Socket.IO |
| `src/API/Controllers/` | Route handlers |
| `src/API/middleware/` | Login token checks |
| `src/Infrastructure/models/` | MongoDB models |
| `tests/` | Postman tests (outdated: many were written before login checks were added, and fail) |

> Some routes have no login check, including the ones that delete all records. This is a showcase project; secure those routes before hosting it publicly.
