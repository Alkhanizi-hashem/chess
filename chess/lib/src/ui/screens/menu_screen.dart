import 'package:flutter/material.dart';

import '../../data/game_repository.dart';
import '../../domain/game.dart';
import '../components.dart';
import '../theme.dart';
import 'game_screen.dart';
import 'waiting_room_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.repository, required this.player});

  final GameRepository repository;
  final Player player;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 720;
              final welcome = _Welcome(player: player);
              final actions = _Actions(repository: repository, player: player);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                child: Column(
                  children: [
                    ScreenHeader(
                      title: 'REGALIA',
                      subtitle: 'The noble game, reimagined',
                      leading: const RegaliaMark(),
                    ),
                    SizedBox(height: wide ? 64 : 44),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: welcome),
                          const SizedBox(width: 56),
                          SizedBox(width: 360, child: actions),
                        ],
                      )
                    else ...[
                      welcome,
                      const SizedBox(height: 36),
                      actions,
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.player});
  final Player player;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionLabel('The next move is yours'),
      const SizedBox(height: 14),
      Text(
        'Play with\npurpose.',
        style: Theme.of(context).textTheme.displayLarge,
      ),
      const SizedBox(height: 18),
      Text(
        'Enter an open table or create a private match. Every board is a new contest of patience and precision.',
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(color: RegaliaColors.muted),
      ),
      const SizedBox(height: 28),
      Row(
        children: [
          PlayerAvatar(name: player.name, size: 50),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(player.name, style: Theme.of(context).textTheme.titleMedium),
              Text(
                'Ready to play',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _Actions extends StatefulWidget {
  const _Actions({required this.repository, required this.player});
  final GameRepository repository;
  final Player player;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  late Future<Game?> _activeGame;

  @override
  void initState() {
    super.initState();
    _activeGame = widget.repository.activeGame(widget.player.id);
  }

  Future<void> _open(BuildContext context, WaitingMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WaitingRoomScreen(
          repository: widget.repository,
          player: widget.player,
          mode: mode,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _activeGame = widget.repository.activeGame(widget.player.id);
      });
    }
  }

  Future<void> _resume(Game game) async {
    final resumed = await widget.repository.reconnect(
      game.id,
      widget.player.id,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          repository: widget.repository,
          player: widget.player,
          initialGame: resumed,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _activeGame = widget.repository.activeGame(widget.player.id);
      });
    }
  }

  Future<void> _playBot() async {
    final botRepository = DemoGameRepository();
    final game = await botRepository.createBotGame(widget.player);
    if (!mounted) {
      botRepository.dispose();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(
          repository: botRepository,
          player: widget.player,
          initialGame: game,
        ),
      ),
    );
    botRepository.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder<Game?>(
        future: _activeGame,
        builder: (context, snapshot) {
          final game = snapshot.data;
          if (game == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ResumeMatchCard(
              waiting: game.status == GameStatus.waiting,
              onPressed: () => _resume(game),
            ),
          );
        },
      ),
      _ModeCard(
        key: const Key('play-online'),
        onPressed: () => _open(context, WaitingMode.public),
        icon: Icons.public_rounded,
        eyebrow: 'OPEN MATCHMAKING',
        title: 'Public match',
        description:
            'Join an open table or host one for the next available player.',
        primary: true,
      ),
      const SizedBox(height: 12),
      _ModeCard(
        key: const Key('private-match'),
        onPressed: () => _open(context, WaitingMode.invite),
        icon: Icons.lock_outline_rounded,
        eyebrow: 'INVITATION CODE',
        title: 'Private match',
        description: 'Create a private table or enter a code you received.',
      ),
      const SizedBox(height: 12),
      _ModeCard(
        key: const Key('play-bot'),
        onPressed: _playBot,
        icon: Icons.smart_toy_outlined,
        eyebrow: 'OFFLINE PRACTICE',
        title: 'Play a bot',
        description:
            'Start immediately against a local opponent. No server needed.',
      ),
    ],
  );
}

class _ResumeMatchCard extends StatelessWidget {
  const _ResumeMatchCard({required this.waiting, required this.onPressed});

  final bool waiting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: RegaliaColors.emerald.withValues(alpha: .18),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFF326853)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.replay_rounded, color: Color(0xFF72CAA8)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    waiting ? 'Return to your table' : 'Resume active match',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    waiting
                        ? 'Your table is still waiting for an opponent.'
                        : 'Reconnect before the grace period expires.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: RegaliaColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded),
          ],
        ),
      ),
    ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    this.primary = false,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final foreground = primary ? RegaliaColors.ink : RegaliaColors.ivory;
    final secondary = primary ? const Color(0xFF35423B) : RegaliaColors.muted;
    return Material(
      color: primary ? RegaliaColors.brass : RegaliaColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: primary ? RegaliaColors.brass : const Color(0xFF2B4038),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: primary
                      ? RegaliaColors.ink.withValues(alpha: .1)
                      : RegaliaColors.raised,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: foreground),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: secondary,
                        fontSize: 10,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: secondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}
