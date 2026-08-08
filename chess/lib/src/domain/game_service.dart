import 'dart:async';

import 'package:chess/chess.dart' as rules;
import 'package:uuid/uuid.dart';

import 'game.dart';

class GameService {
  GameService({
    this._uuid = const Uuid(),
    this.disconnectGrace = const Duration(seconds: 60),
  });

  final Uuid _uuid;
  final Duration disconnectGrace;
  final Map<String, Game> _games = {};
  final Map<String, Timer> _disconnectTimers = {};
  final StreamController<Game> _events = StreamController.broadcast();

  Stream<Game> get events => _events.stream;
  List<Game> get publicGames => _games.values
      .where((game) => game.isPublic && game.status == GameStatus.waiting)
      .toList(growable: false);

  Game createGame(Player host, {bool isPublic = true}) {
    final board = rules.Chess();
    final game = Game(
      id: _uuid.v4(),
      white: host,
      fen: board.fen,
      status: GameStatus.waiting,
      turn: 'white',
      moves: const [],
      inviteCode: isPublic ? null : _uuid.v4().substring(0, 6).toUpperCase(),
      isPublic: isPublic,
    );
    _save(game);
    return game;
  }

  Game getGame(String id) {
    final game = _games[id];
    if (game == null) throw const GameException('Game not found.', 404);
    return game;
  }

  Game? activeGameForPlayer(String playerId) =>
      _games.values.cast<Game?>().firstWhere(
        (game) =>
            game != null &&
            !game.isTerminal &&
            (game.white.id == playerId || game.black?.id == playerId),
        orElse: () => null,
      );

  Game joinGame(String id, Player guest) {
    final game = getGame(id);
    if (game.status != GameStatus.waiting || game.black != null) {
      throw const GameException('This table is no longer available.', 409);
    }
    if (game.white.id == guest.id) {
      throw const GameException('You cannot play against yourself.');
    }
    final joined = _copy(
      game,
      black: guest,
      status: GameStatus.active,
      message: '${game.white.name} plays first as White.',
    );
    _save(joined);
    return joined;
  }

  Game joinInvite(String code, Player guest) {
    final game = _games.values.cast<Game?>().firstWhere(
      (item) => item?.inviteCode == code.toUpperCase(),
      orElse: () => null,
    );
    if (game == null) throw const GameException('Invite code not found.', 404);
    return joinGame(game.id, guest);
  }

  Game move({
    required String gameId,
    required String playerId,
    required String from,
    required String to,
    String promotion = 'q',
  }) {
    final game = getGame(gameId);
    if (game.status != GameStatus.active) {
      throw const GameException('This game is not active.', 409);
    }
    if (game.disconnectedPlayerId != null) {
      throw const GameException(
        'Moves are paused while a player reconnects.',
        409,
      );
    }
    final expectedId = game.turn == 'white' ? game.white.id : game.black?.id;
    if (expectedId != playerId) {
      throw const GameException('Wait for your turn.', 403);
    }

    final board = rules.Chess.fromFEN(game.fen);
    final moved = board.move({'from': from, 'to': to, 'promotion': promotion});
    if (!moved) throw const GameException('That move is not legal.');

    var status = GameStatus.active;
    String? winnerId;
    String message = game.turn == 'white' ? "Black's turn" : "White's turn";
    if (board.in_checkmate) {
      status = GameStatus.checkmate;
      winnerId = playerId;
      message = 'Checkmate. ${_playerName(game, playerId)} wins.';
    } else if (board.in_stalemate) {
      status = GameStatus.stalemate;
      message = 'Game over. Draw by stalemate.';
    } else if (board.in_draw) {
      status = GameStatus.draw;
      message = 'Game over. The position is drawn.';
    } else if (board.in_check) {
      message = 'Check. $message.';
    }

    final updated = _copy(
      game,
      fen: board.fen,
      status: status,
      turn: board.turn == rules.Color.WHITE ? 'white' : 'black',
      moves: [...game.moves, '$from$to'],
      winnerId: winnerId,
      message: message,
    );
    _save(updated);
    return updated;
  }

  Game restart(String gameId, String playerId) {
    final game = getGame(gameId);
    if (playerId != game.white.id && playerId != game.black?.id) {
      throw const GameException('Only players may restart this game.', 403);
    }
    if (game.black == null) {
      throw const GameException('An opponent is required.');
    }
    final board = rules.Chess();
    final restarted = Game(
      id: game.id,
      white: game.black!,
      black: game.white,
      fen: board.fen,
      status: GameStatus.active,
      turn: 'white',
      moves: const [],
      isPublic: game.isPublic,
      message: '${game.black!.name} plays first as White.',
    );
    _save(restarted);
    return restarted;
  }

  Game surrender(String gameId, String playerId) {
    final game = getGame(gameId);
    if (game.status != GameStatus.active) {
      throw const GameException('Only an active game can be surrendered.', 409);
    }
    final winner = _opponent(game, playerId);
    _disconnectTimers.remove(game.id)?.cancel();
    final surrendered = _copy(
      game,
      status: GameStatus.resigned,
      winnerId: winner.id,
      message: '${_playerName(game, playerId)} resigned. ${winner.name} wins.',
      clearDisconnection: true,
    );
    _save(surrendered);
    return surrendered;
  }

  Game leave(String gameId, String playerId) {
    final game = getGame(gameId);
    _requirePlayer(game, playerId);
    if (game.status == GameStatus.waiting) {
      final cancelled = _copy(
        game,
        status: GameStatus.cancelled,
        message: 'The table was closed by its host.',
      );
      _save(cancelled);
      return cancelled;
    }
    if (game.status != GameStatus.active) return game;
    return _disconnect(game, playerId);
  }

  void disconnectPlayer(String playerId) {
    for (final game in _games.values.toList(growable: false)) {
      if (game.status == GameStatus.active &&
          (game.white.id == playerId || game.black?.id == playerId)) {
        _disconnect(game, playerId);
      }
    }
  }

  Game reconnect(String gameId, String playerId) {
    final game = getGame(gameId);
    _requirePlayer(game, playerId);
    if (game.status != GameStatus.active ||
        game.disconnectedPlayerId != playerId) {
      return game;
    }
    _disconnectTimers.remove(game.id)?.cancel();
    final reconnected = _copy(
      game,
      message: '${_playerName(game, playerId)} reconnected.',
      clearDisconnection: true,
    );
    _save(reconnected);
    return reconnected;
  }

  Game _disconnect(Game game, String playerId) {
    _requirePlayer(game, playerId);
    if (game.disconnectedPlayerId != null &&
        game.disconnectedPlayerId != playerId) {
      return game;
    }
    final deadline = DateTime.now().toUtc().add(disconnectGrace);
    final disconnected = _copy(
      game,
      disconnectedPlayerId: playerId,
      reconnectDeadline: deadline,
      message: '${_playerName(game, playerId)} disconnected.',
    );
    _save(disconnected);
    _disconnectTimers.remove(game.id)?.cancel();
    _disconnectTimers[game.id] = Timer(disconnectGrace, () {
      final current = _games[game.id];
      if (current == null ||
          current.status != GameStatus.active ||
          current.disconnectedPlayerId != playerId) {
        return;
      }
      final winner = _opponent(current, playerId);
      final abandoned = _copy(
        current,
        status: GameStatus.abandoned,
        winnerId: winner.id,
        message:
            '${_playerName(current, playerId)} did not reconnect. ${winner.name} wins by forfeit.',
        clearDisconnection: true,
      );
      _disconnectTimers.remove(game.id);
      _save(abandoned);
    });
    return disconnected;
  }

  void _save(Game game) {
    _games[game.id] = game;
    _events.add(game);
  }

  String _playerName(Game game, String id) =>
      game.white.id == id ? game.white.name : game.black?.name ?? 'Player';

  void _requirePlayer(Game game, String playerId) {
    if (game.white.id != playerId && game.black?.id != playerId) {
      throw const GameException('Only players may perform this action.', 403);
    }
  }

  Player _opponent(Game game, String playerId) {
    _requirePlayer(game, playerId);
    final opponent = game.white.id == playerId ? game.black : game.white;
    if (opponent == null) throw const GameException('An opponent is required.');
    return opponent;
  }

  Game _copy(
    Game game, {
    Player? black,
    String? fen,
    GameStatus? status,
    String? turn,
    List<String>? moves,
    String? winnerId,
    String? message,
    String? disconnectedPlayerId,
    DateTime? reconnectDeadline,
    bool clearDisconnection = false,
  }) => Game(
    id: game.id,
    white: game.white,
    black: black ?? game.black,
    fen: fen ?? game.fen,
    status: status ?? game.status,
    turn: turn ?? game.turn,
    moves: moves ?? game.moves,
    winnerId: winnerId,
    message: message ?? game.message,
    inviteCode: game.inviteCode,
    isPublic: game.isPublic,
    disconnectedPlayerId: clearDisconnection
        ? null
        : disconnectedPlayerId ?? game.disconnectedPlayerId,
    reconnectDeadline: clearDisconnection
        ? null
        : reconnectDeadline ?? game.reconnectDeadline,
  );
}
