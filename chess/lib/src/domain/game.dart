enum GameStatus {
  waiting,
  active,
  checkmate,
  stalemate,
  draw,
  resigned,
  abandoned,
  cancelled,
}

class Player {
  const Player({required this.id, required this.name, required this.rating});

  final String id;
  final String name;
  final int rating;

  Map<String, Object> toJson() => {'id': id, 'name': name, 'rating': rating};

  factory Player.fromJson(Map<String, dynamic> json) => Player(
    id: json['id'] as String,
    name: json['name'] as String,
    rating: json['rating'] as int,
  );
}

class Game {
  const Game({
    required this.id,
    required this.white,
    this.black,
    required this.fen,
    required this.status,
    required this.turn,
    required this.moves,
    this.winnerId,
    this.message,
    this.inviteCode,
    this.isPublic = true,
    this.disconnectedPlayerId,
    this.reconnectDeadline,
  });

  final String id;
  final Player white;
  final Player? black;
  final String fen;
  final GameStatus status;
  final String turn;
  final List<String> moves;
  final String? winnerId;
  final String? message;
  final String? inviteCode;
  final bool isPublic;
  final String? disconnectedPlayerId;
  final DateTime? reconnectDeadline;

  bool get isTerminal => const {
    GameStatus.checkmate,
    GameStatus.stalemate,
    GameStatus.draw,
    GameStatus.resigned,
    GameStatus.abandoned,
    GameStatus.cancelled,
  }.contains(status);

  Map<String, Object?> toJson() => {
    'id': id,
    'white': white.toJson(),
    'black': black?.toJson(),
    'fen': fen,
    'status': status.name,
    'turn': turn,
    'moves': moves,
    'winnerId': winnerId,
    'message': message,
    'inviteCode': inviteCode,
    'isPublic': isPublic,
    'disconnectedPlayerId': disconnectedPlayerId,
    'reconnectDeadline': reconnectDeadline?.toUtc().toIso8601String(),
  };

  factory Game.fromJson(Map<String, dynamic> json) => Game(
    id: json['id'] as String,
    white: Player.fromJson(json['white'] as Map<String, dynamic>),
    black: json['black'] == null
        ? null
        : Player.fromJson(json['black'] as Map<String, dynamic>),
    fen: json['fen'] as String,
    status: GameStatus.values.byName(json['status'] as String),
    turn: json['turn'] as String,
    moves: List<String>.from(json['moves'] as List),
    winnerId: json['winnerId'] as String?,
    message: json['message'] as String?,
    inviteCode: json['inviteCode'] as String?,
    isPublic: json['isPublic'] as bool? ?? true,
    disconnectedPlayerId: json['disconnectedPlayerId'] as String?,
    reconnectDeadline: json['reconnectDeadline'] == null
        ? null
        : DateTime.parse(json['reconnectDeadline'] as String),
  );
}

class GameException implements Exception {
  const GameException(this.message, [this.statusCode = 400]);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
