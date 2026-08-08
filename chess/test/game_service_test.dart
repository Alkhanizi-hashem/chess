import 'package:flutter_test/flutter_test.dart';
import 'package:regalia_chess/src/domain/game.dart';
import 'package:regalia_chess/src/domain/game_service.dart';

void main() {
  const white = Player(id: 'white', name: 'Ada', rating: 1400);
  const black = Player(id: 'black', name: 'Turing', rating: 1400);

  late GameService service;
  late Game game;

  setUp(() {
    service = GameService();
    game = service.joinGame(service.createGame(white).id, black);
  });

  test('white always moves first and out-of-turn moves are rejected', () {
    expect(game.turn, 'white');
    expect(
      () => service.move(
        gameId: game.id,
        playerId: black.id,
        from: 'e7',
        to: 'e5',
      ),
      throwsA(isA<GameException>()),
    );

    final moved = service.move(
      gameId: game.id,
      playerId: white.id,
      from: 'e2',
      to: 'e4',
    );
    expect(moved.turn, 'black');
  });

  test('illegal chess moves do not alter the position', () {
    final originalFen = game.fen;
    expect(
      () => service.move(
        gameId: game.id,
        playerId: white.id,
        from: 'e2',
        to: 'e5',
      ),
      throwsA(isA<GameException>()),
    );
    expect(service.getGame(game.id).fen, originalFen);
  });

  test('checkmate ends the game and identifies the winner', () {
    service.move(gameId: game.id, playerId: white.id, from: 'f2', to: 'f3');
    service.move(gameId: game.id, playerId: black.id, from: 'e7', to: 'e5');
    service.move(gameId: game.id, playerId: white.id, from: 'g2', to: 'g4');
    final result = service.move(
      gameId: game.id,
      playerId: black.id,
      from: 'd8',
      to: 'h4',
    );

    expect(result.status, GameStatus.checkmate);
    expect(result.winnerId, black.id);
    expect(result.message, contains('Turing wins'));
  });

  test('restart swaps colors and gives the new white player first move', () {
    final restarted = service.restart(game.id, white.id);
    expect(restarted.white.id, black.id);
    expect(restarted.black?.id, white.id);
    expect(restarted.turn, 'white');
    expect(restarted.moves, isEmpty);
  });

  test('surrender ends the game and awards the opponent', () {
    final result = service.surrender(game.id, white.id);

    expect(result.status, GameStatus.resigned);
    expect(result.winnerId, black.id);
    expect(result.message, contains('Ada resigned'));
  });

  test('a player can reconnect before the disconnect deadline', () async {
    final shortService = GameService(
      disconnectGrace: const Duration(milliseconds: 40),
    );
    final shortGame = shortService.joinGame(
      shortService.createGame(white).id,
      black,
    );

    final disconnected = shortService.leave(shortGame.id, white.id);
    expect(disconnected.disconnectedPlayerId, white.id);
    expect(disconnected.reconnectDeadline, isNotNull);

    final reconnected = shortService.reconnect(shortGame.id, white.id);
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(reconnected.disconnectedPlayerId, isNull);
    expect(shortService.getGame(shortGame.id).status, GameStatus.active);
  });

  test('disconnect timeout awards a forfeit win', () async {
    final shortService = GameService(
      disconnectGrace: const Duration(milliseconds: 20),
    );
    final shortGame = shortService.joinGame(
      shortService.createGame(white).id,
      black,
    );

    shortService.leave(shortGame.id, white.id);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final result = shortService.getGame(shortGame.id);

    expect(result.status, GameStatus.abandoned);
    expect(result.winnerId, black.id);
    expect(result.message, contains('wins by forfeit'));
  });
}
