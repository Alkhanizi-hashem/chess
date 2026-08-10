import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regalia_chess/src/data/game_repository.dart';
import 'package:regalia_chess/src/domain/game.dart';
import 'package:regalia_chess/src/domain/game_service.dart';
import 'package:regalia_chess/src/ui/screens/game_screen.dart';
import 'package:regalia_chess/src/ui/theme.dart';

void main() {
  testWidgets('selecting a piece marks only its legal destinations', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _TestRepository();
    const player = Player(id: 'white', name: 'White', rating: 1200);
    final waiting = repository.service.createGame(player);
    final game = repository.service.joinGame(
      waiting.id,
      const Player(id: 'black', name: 'Black', rating: 1200),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: regaliaTheme(),
        home: GameScreen(
          repository: repository,
          player: player,
          initialGame: game,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('White pawn on e2'));
    await tester.pump();

    expect(
      find.bySemanticsLabel('Empty square on e3, legal move'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Empty square on e4, legal move'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Empty square on e5, legal move'),
      findsNothing,
    );
  });

  testWidgets('host enters a private game and activates when opponent joins', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _TestRepository();
    const player = Player(id: 'white', name: 'White', rating: 1200);
    final waiting = repository.service.createGame(player, isPublic: false);

    await tester.pumpWidget(
      MaterialApp(
        theme: regaliaTheme(),
        home: GameScreen(
          repository: repository,
          player: player,
          initialGame: waiting,
        ),
      ),
    );

    expect(find.text('WAITING FOR OPPONENT'), findsOneWidget);
    expect(find.byKey(const Key('in-game-invite-code')), findsOneWidget);
    expect(find.text(waiting.inviteCode!), findsOneWidget);

    repository.service.joinGame(
      waiting.id,
      const Player(id: 'black', name: 'Black', rating: 1200),
    );
    await tester.pump();

    expect(find.text('WAITING FOR OPPONENT'), findsNothing);
    expect(find.text('Black'), findsWidgets);
    expect(find.text('YOUR TURN'), findsOneWidget);
  });

  testWidgets('mobile board stays above bounded move history', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _TestRepository();
    const player = Player(id: 'white', name: 'White', rating: 1200);
    final active = repository.service.joinGame(
      repository.service.createGame(player).id,
      const Player(id: 'black', name: 'Black', rating: 1200),
    );
    final gameWithHistory = Game(
      id: active.id,
      white: active.white,
      black: active.black,
      fen: active.fen,
      status: active.status,
      turn: active.turn,
      moves: List.generate(40, (index) => 'e2e4'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: regaliaTheme(),
        home: GameScreen(
          repository: repository,
          player: player,
          initialGame: gameWithHistory,
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.bySemanticsLabel('Black rook on a8')).dy,
      lessThan(160),
    );
    expect(find.byType(Chip), findsWidgets);
  });
}

class _TestRepository implements GameRepository {
  final GameService service = GameService();

  @override
  Stream<Game> get updates => service.events;

  @override
  Future<Game> create(Player player, {required bool isPublic}) async =>
      service.createGame(player, isPublic: isPublic);

  @override
  Future<Game> join(String gameId, Player player) async =>
      service.joinGame(gameId, player);

  @override
  Future<Game> joinInvite(String code, Player player) async =>
      service.joinInvite(code, player);

  @override
  Future<Game> move(
    String gameId,
    String playerId,
    String from,
    String to,
  ) async =>
      service.move(gameId: gameId, playerId: playerId, from: from, to: to);

  @override
  Future<List<Game>> publicGames() async => service.publicGames;

  @override
  Future<Game> restart(String gameId, String playerId) async =>
      service.restart(gameId, playerId);

  @override
  Future<Game?> activeGame(String playerId) async =>
      service.activeGameForPlayer(playerId);

  @override
  Future<Game> leave(String gameId, String playerId) async =>
      service.leave(gameId, playerId);

  @override
  Future<Game> reconnect(String gameId, String playerId) async =>
      service.reconnect(gameId, playerId);

  @override
  Future<Game> surrender(String gameId, String playerId) async =>
      service.surrender(gameId, playerId);

  @override
  void dispose() {}
}
