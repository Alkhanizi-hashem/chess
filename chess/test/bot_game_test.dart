import 'package:flutter_test/flutter_test.dart';
import 'package:regalia_chess/src/data/game_repository.dart';
import 'package:regalia_chess/src/domain/game.dart';

void main() {
  test(
    'bot game starts immediately and bot replies with a legal move',
    () async {
      final repository = DemoGameRepository();
      const player = Player(id: 'human', name: 'Human', rating: 1200);
      final game = await repository.createBotGame(player);

      expect(game.status, GameStatus.active);
      expect(game.white.id, player.id);
      expect(game.black?.name, 'Regalia Bot');

      await repository.move(game.id, player.id, 'e2', 'e4');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final updated = await repository.activeGame(player.id);

      expect(updated?.moves, hasLength(2));
      expect(updated?.turn, 'white');
      repository.dispose();
    },
  );
}
