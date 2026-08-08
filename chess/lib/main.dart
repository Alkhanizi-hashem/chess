import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'src/data/game_repository.dart';
import 'src/domain/game.dart';
import 'src/ui/screens/menu_screen.dart';
import 'src/ui/theme.dart';

void main() => runApp(const RegaliaApp());

class RegaliaApp extends StatefulWidget {
  const RegaliaApp({super.key, this.repository});

  final GameRepository? repository;

  @override
  State<RegaliaApp> createState() => _RegaliaAppState();
}

class _RegaliaAppState extends State<RegaliaApp> {
  late final GameRepository repository;
  Player? player;
  static const _apiUrl = String.fromEnvironment('CHESS_API_URL');
  static const _configuredId = String.fromEnvironment('CHESS_PLAYER_ID');
  static const _configuredName = String.fromEnvironment('CHESS_PLAYER_NAME');
  static const _configuredRating = int.fromEnvironment(
    'CHESS_PLAYER_RATING',
    defaultValue: 1200,
  );

  @override
  void initState() {
    super.initState();
    repository =
        widget.repository ??
        (_apiUrl.isEmpty
            ? DemoGameRepository()
            : RemoteGameRepository(_apiUrl));
    if (widget.repository != null) {
      player = const Player(id: 'test-player', name: 'Guest', rating: 1200);
    } else {
      _loadPlayer();
    }
  }

  Future<void> _loadPlayer() async {
    if (_configuredId.isNotEmpty) {
      if (mounted) {
        setState(() {
          player = Player(
            id: _configuredId,
            name: _configuredName.isEmpty ? 'Guest' : _configuredName,
            rating: _configuredRating,
          );
        });
      }
      return;
    }

    final preferences = await SharedPreferences.getInstance();
    var id = preferences.getString('regalia_player_id');
    if (id == null) {
      id = const Uuid().v4();
      await preferences.setString('regalia_player_id', id);
    }
    var name = preferences.getString('regalia_player_name');
    if (name == null) {
      name = 'Player ${id.substring(0, 4).toUpperCase()}';
      await preferences.setString('regalia_player_name', name);
    }
    if (mounted) {
      setState(() => player = Player(id: id!, name: name!, rating: 1200));
    }
  }

  @override
  void dispose() {
    repository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Regalia Chess',
    debugShowCheckedModeBanner: false,
    theme: regaliaTheme(),
    home: player == null
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : MenuScreen(repository: repository, player: player!),
  );
}
