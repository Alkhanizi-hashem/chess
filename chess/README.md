# Regalia Chess

Regalia is a responsive Flutter chess client backed by a server-authoritative Dart API. It supports public matchmaking, private invitation codes, legal move validation, real-time WebSocket updates, turn alerts, surrender, disconnect recovery, terminal game messages, and rematches.

## Architecture

- `lib/src/domain`: shared game contract and authoritative chess rules service
- `lib/src/data`: local demo and remote HTTP/WebSocket repositories
- `lib/src/ui`: adaptive screens, components, and design tokens
- `server/server.dart`: REST and WebSocket multiplayer server
- `test`: chess-rule and critical navigation coverage

The server owns turn order, move legality, checkmate, stalemate, draw, and restart state. The client never mutates a board optimistically.

## Run Locally

Install packages and start the backend:

```bash
flutter pub get
dart run server/server.dart
```

Start the app against the backend:

```bash
flutter run --dart-define=CHESS_API_URL=http://localhost:8080
```

For Android emulators, use `http://10.0.2.2:8080`. Without `CHESS_API_URL`, Regalia runs with an in-memory demo transport and simulated opponents, which is useful for UI evaluation.

Player identity is configured per client. Two local players can be started with different device targets or browser profiles:

```bash
flutter run -d chrome --web-port=5001 \
  --dart-define=CHESS_API_URL=http://localhost:8080 \
  --dart-define=CHESS_PLAYER_ID=alice \
  --dart-define=CHESS_PLAYER_NAME=Alice

flutter run -d chrome --web-port=5002 \
  --dart-define=CHESS_API_URL=http://localhost:8080 \
  --dart-define=CHESS_PLAYER_ID=bob \
  --dart-define=CHESS_PLAYER_NAME=Bob
```

Each native installation automatically creates and persists a unique player ID, so the same build can be installed on two phones. When both phones are on the same Wi-Fi as the server computer, build or run each app with the computer's LAN address:

```bash
flutter run -d <PHONE_DEVICE_ID> \
  --dart-define=CHESS_API_URL=http://<COMPUTER_LAN_IP>:8080
```

Before launching the app, open `http://<COMPUTER_LAN_IP>:8080/health` in each phone's browser. If it does not return `{"status":"ok"}`, the app cannot create or join games. Keep `dart run server/server.dart` running and allow incoming connections through the computer firewall.

For phones on different Wi-Fi or cellular networks, deploy `server/server.dart` to a public host with HTTPS/WSS and build both apps with that public URL. A private LAN address such as `172.20.10.3` is not reachable over the internet.

## API

| Method | Route | Purpose |
| --- | --- | --- |
| `GET` | `/health` | Service health |
| `GET` | `/games/public` | List waiting public games |
| `GET` | `/games/:id` | Read current game state |
| `POST` | `/games` | Create public or private game |
| `POST` | `/games/:id/join` | Join a public game |
| `POST` | `/games/join-invite` | Join with invitation code |
| `POST` | `/games/:id/moves` | Submit a server-validated move |
| `POST` | `/games/:id/restart` | Restart and swap colors |
| `POST` | `/games/:id/surrender` | Resign and award the opponent |
| `POST` | `/games/:id/leave` | Start the reconnect grace period |
| `POST` | `/games/:id/reconnect` | Resume before the grace deadline |
| `GET` | `/players/:id/active-game` | Find a resumable game |
| `GET` | `/ws?playerId=:id` | Receive updates and track presence |

An active player who disconnects has 60 seconds to reconnect. Moves pause during this grace period. If the deadline expires, the connected opponent wins by forfeit. Waiting hosts can close their table without creating a result.

## Quality Checks

```bash
flutter analyze
flutter test
flutter build web
```

For production, place the server behind TLS, replace the in-memory game store with persistent storage, and add authenticated player identities before exposing the API publicly.
