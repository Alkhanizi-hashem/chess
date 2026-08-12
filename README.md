# Regalia Chess

Regalia is a responsive Flutter chess client with offline bot play and an optional server-authoritative multiplayer mode. The bundled Dart server exposes REST endpoints for game actions and a WebSocket channel for real-time state updates.

## Features

- Offline practice against a local bot with no server configuration
- Public tables and private matches with six-character invitation codes
- Server-side turn enforcement and legal move validation
- Check, checkmate, stalemate, draw, resignation, and rematch handling
- Legal destination and capture indicators on the board
- Board orientation based on the player's assigned color
- Move history and live turn notifications
- Active-game discovery and a 60-second reconnect grace period
- Responsive phone and wide-screen layouts
- Persisted per-installation player identity through SharedPreferences

## Tech Stack

- Flutter and Dart 3.12+
- `chess` for FEN state and chess-rule validation
- `chess_vectors_flutter` for scalable piece artwork
- Shelf, Shelf Router, and Shelf WebSocket for the multiplayer server
- `http` and `web_socket_channel` for the remote client transport
- SharedPreferences and UUID for local player identity

## Project Structure

```text
chess/
|-- lib/
|   |-- main.dart               App bootstrap and player identity
|   `-- src/
|       |-- data/               Demo and remote game repositories
|       |-- domain/             Game models and authoritative rules service
|       `-- ui/                 Theme, components, and app screens
|-- server/server.dart          In-memory REST and WebSocket server
`-- test/                       Rules, bot, board, and widget tests
```

The `GameService` owns game state, move legality, turn order, terminal results, and disconnect timers. The UI submits moves through a repository and renders the returned FEN rather than mutating a board optimistically.

## Getting Started

### Prerequisites

- A Flutter SDK that includes Dart 3.12.2 or newer
- A configured Flutter device or browser
- Two client instances for testing multiplayer

### Offline Bot Mode

From the repository root:

```sh
cd chess
flutter pub get
flutter run
```

When `CHESS_API_URL` is omitted, the app uses its in-process demo repository. Select **Play a bot** for a complete offline game. Public and private multiplayer require the bundled server.

### Multiplayer Mode

Start the server from the nested Flutter project:

```sh
cd chess
dart run server/server.dart
```

It listens on port `8080` by default and binds to all IPv4 interfaces. In another terminal, run the client with a reachable base URL:

```sh
cd chess
flutter run --dart-define=CHESS_API_URL=http://localhost:8080
```

Use `http://10.0.2.2:8080` for an Android emulator or `http://<COMPUTER_LAN_IP>:8080` for a physical device. Confirm `http://<HOST>:8080/health` is reachable before opening a table.

The server port can be changed with its `PORT` environment variable:

```sh
PORT=9000 dart run server/server.dart
```

### Client Configuration

All client settings are compile-time Dart defines:

| Define | Purpose | Default |
| --- | --- | --- |
| `CHESS_API_URL` | REST base URL; WebSocket URL is derived from it | Empty, local demo repository |
| `CHESS_PLAYER_ID` | Stable identity for a test client | Generated and persisted UUID |
| `CHESS_PLAYER_NAME` | Display name used with a configured ID | `Guest`; generated installs use `Player XXXX` |
| `CHESS_PLAYER_RATING` | Displayed player rating | `1200` |

For example, two browser clients can use different ports and identities while sharing one server:

```sh
flutter run -d chrome --web-port=5001 \
  --dart-define=CHESS_API_URL=http://localhost:8080 \
  --dart-define=CHESS_PLAYER_ID=alice \
  --dart-define=CHESS_PLAYER_NAME=Alice

flutter run -d chrome --web-port=5002 \
  --dart-define=CHESS_API_URL=http://localhost:8080 \
  --dart-define=CHESS_PLAYER_ID=bob \
  --dart-define=CHESS_PLAYER_NAME=Bob
```

## Usage

- **Public match:** join a listed waiting table or host a new one.
- **Private match:** create a code, share it with another client, and wait on the board.
- **Play a bot:** start a local game immediately.
- **Leave temporarily:** begin the 60-second reconnect window and pause moves.
- **Surrender:** end an active game and award the opponent the win.
- **Rematch:** reset the board and swap player colors.

## Server Limitations

The bundled server is intended for local development. Games and connections are held only in memory, so restarting the process removes every game. Player IDs are trusted client input and there is no account authentication. Add persistence, authenticated identities, and TLS before exposing it publicly.

## Quality Checks

```sh
cd chess
flutter analyze
flutter test
flutter build web
```
