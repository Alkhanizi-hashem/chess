import 'dart:async';

import 'package:chess/chess.dart' as rules;
import 'package:chess_vectors_flutter/chess_vectors_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/game_repository.dart';
import '../../domain/game.dart';
import '../components.dart';
import '../theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.repository,
    required this.player,
    required this.initialGame,
  });

  final GameRepository repository;
  final Player player;
  final Game initialGame;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late Game _game = widget.initialGame;
  StreamSubscription<Game>? _subscription;
  Timer? _countdownTimer;
  String? _selected;
  Map<String, bool> _legalTargets = const {};
  bool _moving = false;
  bool _terminalShown = false;
  bool _isExiting = false;
  int _remainingSeconds = 0;

  bool get _isWhite => _game.white.id == widget.player.id;
  bool get _myTurn =>
      (_game.turn == 'white') == _isWhite && _game.status == GameStatus.active;
  Player? get _opponent => _isWhite ? _game.black : _game.white;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.updates
        .where((game) => game.id == _game.id)
        .listen(_onGameUpdate);
    _syncCountdown();
  }

  void _onGameUpdate(Game game) {
    final wasMyTurn = _myTurn;
    if (!mounted) return;
    setState(() {
      _game = game;
      _selected = null;
      _legalTargets = const {};
    });
    _syncCountdown();
    if (!wasMyTurn && _myTurn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.notifications_active_rounded),
              SizedBox(width: 12),
              Text('Your turn. The board awaits.'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    if (game.isTerminal && !_terminalShown && !_isExiting) {
      _terminalShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }
  }

  void _syncCountdown() {
    _countdownTimer?.cancel();
    final deadline = _game.reconnectDeadline;
    if (deadline == null || _game.isTerminal) {
      _remainingSeconds = 0;
      return;
    }
    void tick() {
      final remaining = deadline.difference(DateTime.now().toUtc()).inSeconds;
      if (!mounted) return;
      setState(() => _remainingSeconds = remaining.clamp(0, 60));
      if (remaining <= 0) _countdownTimer?.cancel();
    }

    tick();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _tapSquare(String square, String? piece) async {
    if (_moving || !_myTurn) return;
    final isOwnPiece =
        piece != null && (piece == piece.toUpperCase()) == _isWhite;
    if (_selected == null) {
      if (isOwnPiece) _selectPiece(square);
      return;
    }
    if (isOwnPiece) {
      if (_selected == square) {
        setState(() {
          _selected = null;
          _legalTargets = const {};
        });
      } else {
        _selectPiece(square);
      }
      return;
    }
    if (!_legalTargets.containsKey(square)) {
      return;
    }
    final from = _selected!;
    setState(() {
      _selected = null;
      _legalTargets = const {};
      _moving = true;
    });
    try {
      final updated = await widget.repository.move(
        _game.id,
        widget.player.id,
        from,
        square,
      );
      if (mounted) setState(() => _game = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  void _selectPiece(String square) {
    final board = rules.Chess.fromFEN(_game.fen);
    final moves = board.moves({'square': square, 'verbose': true});
    setState(() {
      _selected = square;
      _legalTargets = {
        for (final move in moves.cast<Map>())
          move['to'] as String: move['captured'] != null,
      };
    });
  }

  Future<void> _showResult() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(
          _game.winnerId == widget.player.id
              ? Icons.workspace_premium_rounded
              : Icons.handshake_rounded,
          color: RegaliaColors.brass,
          size: 40,
        ),
        title: Text(switch (_game.status) {
          GameStatus.checkmate => 'Checkmate',
          GameStatus.stalemate || GameStatus.draw => 'Game drawn',
          _ => 'Game over',
        }),
        content: Text(
          _game.message ?? 'The game is over.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('LEAVE TABLE'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _restart();
            },
            child: const Text('REMATCH'),
          ),
        ],
      ),
    );
  }

  Future<void> _restart() async {
    try {
      final game = await widget.repository.restart(_game.id, widget.player.id);
      if (mounted) {
        setState(() {
          _game = game;
          _selected = null;
          _terminalShown = false;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _requestExit() async {
    if (_game.status == GameStatus.waiting) {
      await _leaveGame();
      return;
    }
    if (_game.status != GameStatus.active) {
      if (mounted) Navigator.pop(context);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.flag_outlined, color: RegaliaColors.brass),
        title: const Text('Leave this match?'),
        content: const Text(
          'Leave temporarily to get 60 seconds to reconnect, or surrender now and award the win to your opponent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('KEEP PLAYING'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _leaveGame();
            },
            child: const Text('LEAVE TEMPORARILY'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _surrender();
            },
            style: TextButton.styleFrom(foregroundColor: RegaliaColors.danger),
            child: const Text('SURRENDER'),
          ),
        ],
      ),
    );
  }

  Future<void> _leaveGame() async {
    _isExiting = true;
    try {
      await widget.repository.leave(_game.id, widget.player.id);
      if (mounted) await Navigator.of(context).maybePop();
    } catch (error) {
      _isExiting = false;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _surrender() async {
    try {
      final game = await widget.repository.surrender(
        _game.id,
        widget.player.id,
      );
      _onGameUpdate(game);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    child: Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 820;
            final board = _Board(
              fen: _game.fen,
              whitePerspective: _isWhite,
              selected: _selected,
              legalTargets: _legalTargets,
              enabled: _myTurn && !_moving,
              onTap: _tapSquare,
            );
            final panel = _GamePanel(
              game: _game,
              player: widget.player,
              opponent: _opponent,
              myTurn: _myTurn,
              remainingSeconds: _remainingSeconds,
              onExit: _requestExit,
              onRestart: _game.isTerminal ? _restart : null,
            );
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    children: [
                      _GameHeader(
                        waiting: _game.status == GameStatus.waiting,
                        onBack: _requestExit,
                      ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: wide
                            ? Row(
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Center(child: board),
                                  ),
                                  const SizedBox(width: 30),
                                  Expanded(flex: 3, child: panel),
                                ],
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  children: [
                                    board,
                                    const SizedBox(height: 16),
                                    panel,
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _GameHeader extends StatelessWidget {
  const _GameHeader({required this.waiting, required this.onBack});
  final bool waiting;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        onPressed: onBack,
        icon: const Icon(Icons.close_rounded),
        tooltip: 'Leave game',
      ),
      const SizedBox(width: 8),
      const RegaliaMark(size: 36),
      const SizedBox(width: 12),
      const Expanded(
        child: Text(
          'RAPID MATCH',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.4),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: RegaliaColors.emerald.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          waiting ? 'OPEN' : 'LIVE',
          style: TextStyle(
            color: Color(0xFF72CAA8),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ),
    ],
  );
}

class _GamePanel extends StatelessWidget {
  const _GamePanel({
    required this.game,
    required this.player,
    required this.opponent,
    required this.myTurn,
    required this.remainingSeconds,
    required this.onExit,
    this.onRestart,
  });
  final Game game;
  final Player player;
  final Player? opponent;
  final bool myTurn;
  final int remainingSeconds;
  final VoidCallback onExit;
  final VoidCallback? onRestart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (game.disconnectedPlayerId != null &&
          game.disconnectedPlayerId != player.id) ...[
        _DisconnectBanner(
          playerName: opponent?.name ?? 'Opponent',
          remainingSeconds: remainingSeconds,
        ),
        const SizedBox(height: 10),
      ],
      if (opponent == null)
        _WaitingOpponentCard(game: game)
      else
        _PlayerStrip(
          player: opponent!,
          active: !myTurn,
          side: game.white.id == opponent!.id ? 'White' : 'Black',
        ),
      const SizedBox(height: 10),
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: myTurn ? RegaliaColors.brass : RegaliaColors.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              game.status == GameStatus.waiting
                  ? Icons.person_search_rounded
                  : myTurn
                  ? Icons.bolt_rounded
                  : Icons.hourglass_top_rounded,
              color: myTurn ? RegaliaColors.ink : RegaliaColors.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                game.status == GameStatus.waiting
                    ? 'WAITING FOR OPPONENT'
                    : myTurn
                    ? 'YOUR TURN'
                    : "OPPONENT'S TURN",
                style: TextStyle(
                  color: myTurn ? RegaliaColors.ink : RegaliaColors.ivory,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _PlayerStrip(
        player: player,
        active: myTurn,
        side: game.white.id == player.id ? 'White' : 'Black',
      ),
      const SizedBox(height: 18),
      if (game.message != null)
        Text(
          game.message!,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
        ),
      const SizedBox(height: 14),
      _MoveHistory(moves: game.moves),
      if (!game.isTerminal) ...[
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: onExit,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 52),
            foregroundColor: game.status == GameStatus.waiting
                ? RegaliaColors.muted
                : RegaliaColors.danger,
          ),
          icon: Icon(
            game.status == GameStatus.waiting
                ? Icons.close_rounded
                : Icons.flag_outlined,
          ),
          label: Text(
            game.status == GameStatus.waiting
                ? 'CLOSE TABLE'
                : 'SURRENDER OR LEAVE',
          ),
        ),
      ],
      if (onRestart != null) ...[
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: onRestart,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('PLAY AGAIN'),
        ),
      ],
    ],
  );
}

class _MoveHistory extends StatelessWidget {
  const _MoveHistory({required this.moves});

  final List<String> moves;

  @override
  Widget build(BuildContext context) {
    if (moves.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'No moves yet',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
        ),
      );
    }
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: moves.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => Chip(
          visualDensity: VisualDensity.compact,
          label: Text('${index + 1}. ${moves[index]}'),
        ),
      ),
    );
  }
}

class _DisconnectBanner extends StatelessWidget {
  const _DisconnectBanner({
    required this.playerName,
    required this.remainingSeconds,
  });

  final String playerName;
  final int remainingSeconds;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: RegaliaColors.danger.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: RegaliaColors.danger.withValues(alpha: .35)),
    ),
    child: Row(
      children: [
        const Icon(Icons.wifi_off_rounded, color: RegaliaColors.danger),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$playerName disconnected',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'You win if they do not return in time.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
              ),
            ],
          ),
        ),
        Text(
          '0:${remainingSeconds.toString().padLeft(2, '0')}',
          style: const TextStyle(
            color: RegaliaColors.danger,
            fontFamily: 'monospace',
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}

class _WaitingOpponentCard extends StatelessWidget {
  const _WaitingOpponentCard({required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your table is open',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (game.inviteCode != null) ...[
            Text(
              'INVITATION CODE',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: RegaliaColors.muted,
                fontSize: 11,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    game.inviteCode!,
                    key: const Key('in-game-invite-code'),
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: RegaliaColors.brass,
                      letterSpacing: 5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy invitation code',
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: game.inviteCode!),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Invitation code copied.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ] else
            Text(
              'Your public game is listed in the salon. The match begins as soon as a player joins.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
            ),
        ],
      ),
    ),
  );
}

class _PlayerStrip extends StatelessWidget {
  const _PlayerStrip({
    required this.player,
    required this.active,
    required this.side,
  });
  final Player player;
  final bool active;
  final String side;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          PlayerAvatar(name: player.name, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  side,
                  style: const TextStyle(
                    color: RegaliaColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (active)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: RegaliaColors.brass.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'TO MOVE',
                style: TextStyle(
                  color: RegaliaColors.brass,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Board extends StatelessWidget {
  const _Board({
    required this.fen,
    required this.whitePerspective,
    required this.selected,
    required this.legalTargets,
    required this.enabled,
    required this.onTap,
  });
  final String fen;
  final bool whitePerspective;
  final String? selected;
  final Map<String, bool> legalTargets;
  final bool enabled;
  final Future<void> Function(String square, String? piece) onTap;

  static const _pieceNames = {
    'K': 'White king',
    'Q': 'White queen',
    'R': 'White rook',
    'B': 'White bishop',
    'N': 'White knight',
    'P': 'White pawn',
    'k': 'Black king',
    'q': 'Black queen',
    'r': 'Black rook',
    'b': 'Black bishop',
    'n': 'Black knight',
    'p': 'Black pawn',
  };

  List<String?> _position() {
    final result = <String?>[];
    for (final rank in fen.split(' ').first.split('/')) {
      for (final char in rank.characters) {
        final empty = int.tryParse(char);
        if (empty != null) {
          result.addAll(List<String?>.filled(empty, null));
        } else {
          result.add(char);
        }
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final pieces = _position();
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
          ),
          itemCount: 64,
          itemBuilder: (context, viewIndex) {
            final viewRow = viewIndex ~/ 8;
            final viewCol = viewIndex % 8;
            final row = whitePerspective ? viewRow : 7 - viewRow;
            final col = whitePerspective ? viewCol : 7 - viewCol;
            final index = row * 8 + col;
            final piece = pieces[index];
            final square = '${String.fromCharCode(97 + col)}${8 - row}';
            final light = (row + col).isEven;
            final isSelected = selected == square;
            final isLegal = legalTargets.containsKey(square);
            final isCapture = legalTargets[square] ?? false;
            return Semantics(
              button: true,
              selected: isSelected,
              label:
                  '${_pieceNames[piece] ?? 'Empty square'} on $square${isLegal ? (isCapture ? ', legal capture' : ', legal move') : ''}',
              child: InkWell(
                onTap: enabled ? () => onTap(square, piece) : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? RegaliaColors.brass
                        : (light
                              ? RegaliaColors.lightSquare
                              : RegaliaColors.darkSquare),
                    border: isSelected
                        ? Border.all(color: RegaliaColors.ivory, width: 3)
                        : null,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (piece != null)
                        Padding(
                          padding: const EdgeInsets.all(5),
                          child: RepaintBoundary(child: _ChessPiece(piece)),
                        ),
                      if (isLegal && !isCapture)
                        Center(
                          child: FractionallySizedBox(
                            widthFactor: .28,
                            heightFactor: .28,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF0E4D3C,
                                ).withValues(alpha: .8),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF8ED8BC),
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (isLegal && isCapture)
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFFFD36C),
                                width: 4,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChessPiece extends StatelessWidget {
  const _ChessPiece(this.piece);

  final String piece;

  static const _whiteFill = Color(0xFFFFF9E9);
  static const _whiteStroke = Color(0xFF26332E);
  static const _blackFill = Color(0xFF13201C);
  static const _blackStroke = Color(0xFF050A08);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide;
        return switch (piece) {
          'K' => WhiteKing(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'Q' => WhiteQueen(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'R' => WhiteRook(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'B' => WhiteBishop(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'N' => WhiteKnight(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'P' => WhitePawn(
            size: size,
            fillColor: _whiteFill,
            strokeColor: _whiteStroke,
          ),
          'k' => BlackKing(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          'q' => BlackQueen(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          'r' => BlackRook(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          'b' => BlackBishop(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          'n' => BlackKnight(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          'p' => BlackPawn(
            size: size,
            fillColor: _blackFill,
            strokeColor: _blackStroke,
          ),
          _ => const SizedBox.shrink(),
        };
      },
    );
  }
}
