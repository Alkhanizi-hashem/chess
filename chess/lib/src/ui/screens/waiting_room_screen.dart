import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/game_repository.dart';
import '../../domain/game.dart';
import '../components.dart';
import '../theme.dart';
import 'game_screen.dart';

enum WaitingMode { public, invite }

class WaitingRoomScreen extends StatefulWidget {
  const WaitingRoomScreen({
    super.key,
    required this.repository,
    required this.player,
    required this.mode,
  });

  final GameRepository repository;
  final Player player;
  final WaitingMode mode;

  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  final _codeController = TextEditingController();
  StreamSubscription<Game>? _subscription;
  List<Game> _games = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.updates.listen(_onUpdate);
    _load();
  }

  Future<void> _load() async {
    try {
      final games = await widget.repository.publicGames();
      if (mounted) {
        setState(() {
          _games = games;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  void _onUpdate(Game game) {
    if (mounted) _load();
  }

  Future<void> _join(Game game) async =>
      _run(() => widget.repository.join(game.id, widget.player));

  Future<void> _joinCode() async {
    if (_codeController.text.trim().isEmpty) return;
    await _run(
      () => widget.repository.joinInvite(
        _codeController.text.trim(),
        widget.player,
      ),
    );
  }

  Future<void> _host({required bool isPublic}) async {
    try {
      final game = await widget.repository.create(
        widget.player,
        isPublic: isPublic,
      );
      _openGame(game);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _run(Future<Game> Function() action) async {
    try {
      _openGame(await action());
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _openGame(Game game) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          repository: widget.repository,
          player: widget.player,
          initialGame: game,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              children: [
                ScreenHeader(
                  title: 'The Salon',
                  subtitle: widget.mode == WaitingMode.public
                      ? 'Choose a table or open your own'
                      : 'Create a private match or enter a code',
                  leading: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 28),
                if (_error != null) _ErrorBanner(message: _error!),
                if (widget.mode == WaitingMode.invite)
                  _InvitePanel(
                    controller: _codeController,
                    onCreate: () => _host(isPublic: false),
                    onJoin: _joinCode,
                  )
                else ...[
                  Row(
                    children: [
                      const Expanded(child: SectionLabel('Open tables')),
                      TextButton.icon(
                        onPressed: () => _host(isPublic: true),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('HOST'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_loading)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    Expanded(
                      child: _games.isEmpty
                          ? _EmptyPublicState(
                              onHost: () => _host(isPublic: true),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                itemCount: _games.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final game = _games[index];
                                  return _TableCard(
                                    game: game,
                                    onJoin: () => _join(game),
                                  );
                                },
                              ),
                            ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _EmptyPublicState extends StatelessWidget {
  const _EmptyPublicState({required this.onHost});

  final VoidCallback onHost;

  @override
  Widget build(BuildContext context) => Center(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: RegaliaColors.raised,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.chair_outlined,
                color: RegaliaColors.brass,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No open tables',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Open the first table and wait on the board for an opponent.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onHost,
              icon: const Icon(Icons.add_rounded),
              label: const Text('OPEN A TABLE'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.game, required this.onJoin});
  final Game game;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onJoin,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            PlayerAvatar(name: game.white.name),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.white.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Open public table',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: RegaliaColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: RegaliaColors.brass),
          ],
        ),
      ),
    ),
  );
}

class _InvitePanel extends StatelessWidget {
  const _InvitePanel({
    required this.controller,
    required this.onCreate,
    required this.onJoin,
  });
  final TextEditingController controller;
  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => Expanded(
    child: ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionLabel('Create private match'),
                const SizedBox(height: 14),
                Text(
                  'Create a six-letter invitation code and enter the board while your friend joins.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.link_rounded),
                  label: const Text('CREATE INVITE'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text('OR', style: TextStyle(color: RegaliaColors.muted)),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Invitation code',
            prefixIcon: Icon(Icons.key_rounded),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: onJoin,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 54)),
          child: const Text('JOIN PRIVATE TABLE'),
        ),
      ],
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: RegaliaColors.danger.withValues(alpha: .15),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message, style: const TextStyle(color: RegaliaColors.danger)),
  );
}
