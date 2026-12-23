# FixUp mobile app

The Flutter app for clients, handymen and admins, currently set up for Android. See the [main README](../README.md) for the full project setup.

Copy `.env.example` to `.env`, then:

```bash
flutter pub get
flutter run
```

The app needs the backend on port 3000. `.env.example` lists the URLs to use for a USB phone, an emulator or a phone on Wi-Fi.

| Folder | Contents |
|---|---|
| `lib/src/core/` | API client, login state, live updates, models and theme |
| `lib/src/features/` | Screens, grouped by feature |
| `lib/src/widgets/` | Shared widgets |
