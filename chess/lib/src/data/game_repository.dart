import 'dart:async';
import 'dart:convert';

import 'package:chess/chess.dart' as rules;
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/game.dart';
import '../domain/game_service.dart';

abstract class GameRepository {
  Stream<Game> get updates;
  Future<List<Game>> publicGames();
  Future<Game> create(Player player, {required bool isPublic});
  Future<Game> join(String gameId, Player player);
  Future<Game> joinInvite(String code, Player player);
  Future<Game> move(String gameId, String playerId, String from, String to);
  Future<Game> restart(String gameId, String playerId);
  Future<Game?> activeGame(String playerId);
  Future<Game> surrender(String gameId, String playerId);
  Future<Game> leave(String gameId, String playerId);
  Future<Game> reconnect(String gameId, String playerId);
  void dispose();
}

class DemoGameRepository implements GameRepository {
  DemoGameRepository() {
    _service.createGame(
      const Player(id: 'aria', name: 'Aria Vale', rating: 1384),
    );
    _service.createGame(
      const Player(id: 'noah', name: 'Noah Stone', rating: 1260),
    );
    _service.createGame(
      const Player(id: 'mira', name: 'Mira Chen', rating: 1512),
    );
  }

  final GameService _service = GameService();

  @override
  Stream<Game> get updates => _service.events;

  @override
  Future<List<Game>> publicGames() async => _service.publicGames;

  @override
  Future<Game> create(Player player, {required bool isPublic}) async {
    final game = _service.createGame(player, isPublic: isPublic);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (_service.getGame(game.id).status == GameStatus.waiting) {
        _service.joinGame(
          game.id,
          const Player(id: 'cassian', name: 'Cassian Reed', rating: 1328),
        );
      }
    });
    return game;
  }

  @override
  Future<Game> join(String gameId, Player player) async {
    final game = _service.joinGame(gameId, player);
    _scheduleOpponent(game, player.id);
    return game;
  }

  @override
  Future<Game> joinInvite(String code, Player player) async =>
      _service.joinInvite(code, player);

  @override
  Future<Game> move(
    String gameId,
    String playerId,
    String from,
    String to,
  ) async {
    final game = _service.move(
      gameId: gameId,
      playerId: playerId,
      from: from,
      to: to,
    );
    _scheduleOpponent(game, playerId);
    return game;
  }

  void _scheduleOpponent(Game game, String humanId) {
    if (game.status != GameStatus.active) return;
    final nextId = game.turn == 'white' ? game.white.id : game.black?.id;
    if (nextId == null || nextId == humanId) return;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      final current = _service.getGame(game.id);
      if (current.status != GameStatus.active) return;
      final board = rules.Chess.fromFEN(current.fen);
      final moves = board.moves({'verbose': true});
      if (moves.isEmpty) return;
      final move = moves[moves.length ~/ 3] as Map;
      _service.move(
        gameId: current.id,
        playerId: nextId,
        from: move['from'] as String,
        to: move['to'] as String,
        promotion: move['promotion'] as String? ?? 'q',
      );
    });
  }

  @override
  Future<Game> restart(String gameId, String playerId) async =>
      _service.restart(gameId, playerId);

  @override
  Future<Game?> activeGame(String playerId) async =>
      _service.activeGameForPlayer(playerId);

  @override
  Future<Game> surrender(String gameId, String playerId) async =>
      _service.surrender(gameId, playerId);

  @override
  Future<Game> leave(String gameId, String playerId) async =>
      _service.leave(gameId, playerId);

  @override
  Future<Game> reconnect(String gameId, String playerId) async =>
      _service.reconnect(gameId, playerId);

  @override
  void dispose() {}
}

class RemoteGameRepository implements GameRepository {
  RemoteGameRepository(String baseUrl) : _base = Uri.parse(baseUrl);

  final Uri _base;
  final StreamController<Game> _events = StreamController.broadcast();
  WebSocketChannel? _socket;
  StreamSubscription<Object?>? _subscription;
  Timer? _reconnectTimer;
  String? _connectedPlayerId;
  bool _disposed = false;

  void _connect(String playerId) {
    if (_connectedPlayerId == playerId && _socket != null) return;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _socket?.sink.close();
    _connectedPlayerId = playerId;
    final socketUri = Uri.parse(
      _base.toString().replaceFirst(RegExp(r'^http'), 'ws'),
    ).replace(path: '/ws', queryParameters: {'playerId': playerId});
    final socket = WebSocketChannel.connect(socketUri);
    _socket = socket;
    _subscription = socket.stream.listen(
      (data) {
        final json = jsonDecode(data as String) as Map<String, dynamic>;
        if (json['type'] == 'game.updated') {
          _events.add(Game.fromJson(json['game'] as Map<String, dynamic>));
        }
      },
      onError: (_) {
        _socketDisconnected();
      },
      onDone: _socketDisconnected,
    );
  }

  void _socketDisconnected() {
    _socket = null;
    if (_disposed ||
        _connectedPlayerId == null ||
        _reconnectTimer?.isActive == true) {
      return;
    }
    _reconnectTimer = Timer(
      const Duration(seconds: 2),
      () => _connect(_connectedPlayerId!),
    );
  }

  @override
  Stream<Game> get updates => _events.stream;

  @override
  Future<List<Game>> publicGames() async {
    final data = await _request('GET', '/games/public') as List<dynamic>;
    return data
        .map((item) => Game.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Game> create(Player player, {required bool isPublic}) async {
    _connect(player.id);
    return Game.fromJson(
      await _request('POST', '/games', {
            ...player.toJson(),
            'playerId': player.id,
            'isPublic': isPublic,
          })
          as Map<String, dynamic>,
    );
  }

  @override
  Future<Game> join(String gameId, Player player) async {
    _connect(player.id);
    return Game.fromJson(
      await _request('POST', '/games/$gameId/join', {
            ...player.toJson(),
            'playerId': player.id,
          })
          as Map<String, dynamic>,
    );
  }

  @override
  Future<Game> joinInvite(String code, Player player) async {
    _connect(player.id);
    return Game.fromJson(
      await _request('POST', '/games/join-invite', {
            ...player.toJson(),
            'playerId': player.id,
            'code': code,
          })
          as Map<String, dynamic>,
    );
  }

  @override
  Future<Game> move(
    String gameId,
    String playerId,
    String from,
    String to,
  ) async {
    _connect(playerId);
    return Game.fromJson(
      await _request('POST', '/games/$gameId/moves', {
            'playerId': playerId,
            'from': from,
            'to': to,
          })
          as Map<String, dynamic>,
    );
  }

  @override
  Future<Game> restart(String gameId, String playerId) async => Game.fromJson(
    await _request('POST', '/games/$gameId/restart', {'playerId': playerId})
        as Map<String, dynamic>,
  );

  @override
  Future<Game?> activeGame(String playerId) async {
    _connect(playerId);
    final data = await _request('GET', '/players/$playerId/active-game');
    return data == null ? null : Game.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Game> surrender(String gameId, String playerId) async => Game.fromJson(
    await _request('POST', '/games/$gameId/surrender', {'playerId': playerId})
        as Map<String, dynamic>,
  );

  @override
  Future<Game> leave(String gameId, String playerId) async => Game.fromJson(
    await _request('POST', '/games/$gameId/leave', {'playerId': playerId})
        as Map<String, dynamic>,
  );

  @override
  Future<Game> reconnect(String gameId, String playerId) async {
    _connect(playerId);
    return Game.fromJson(
      await _request('POST', '/games/$gameId/reconnect', {'playerId': playerId})
          as Map<String, dynamic>,
    );
  }

  Future<Object?> _request(String method, String path, [Object? body]) async {
    final uri = _base.replace(path: path);
    late http.Response response;
    try {
      response =
          await (method == 'GET'
                  ? http.get(uri)
                  : http.post(
                      uri,
                      headers: {'content-type': 'application/json'},
                      body: jsonEncode(body),
                    ))
              .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw GameException(
        'The game server at ${_base.origin} did not respond. Check that the server is running and both phones are on the same Wi-Fi.',
        503,
      );
    } on http.ClientException {
      throw GameException(
        'Cannot reach the game server at ${_base.origin}. Start the server and check this address from the phone.',
        503,
      );
    }
    final data = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      throw GameException(
        (data as Map<String, dynamic>)['error'] as String,
        response.statusCode,
      );
    }
    return data;
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _socket?.sink.close();
    _events.close();
  }
}
