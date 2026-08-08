import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:regalia_chess/src/domain/game.dart';
import 'package:regalia_chess/src/domain/game_service.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() async {
  final service = GameService();
  final handler = _Api(service).handler;
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  stdout.writeln(
    'Regalia server listening on http://${server.address.host}:$port',
  );
}

class _Api {
  _Api(this.service);

  final GameService service;
  final Map<String, int> _connections = {};

  Handler get handler {
    final router = Router()
      ..get('/health', (_) => _json({'status': 'ok'}))
      ..get(
        '/games/public',
        (_) => _json(service.publicGames.map((g) => g.toJson()).toList()),
      )
      ..get('/players/<id>/active-game', _activeGame)
      ..get(
        '/games/<id>',
        (Request _, String id) =>
            _guard(() => _json(service.getGame(id).toJson())),
      )
      ..post('/games', _create)
      ..post('/games/<id>/join', _join)
      ..post('/games/join-invite', _joinInvite)
      ..post('/games/<id>/moves', _move)
      ..post('/games/<id>/restart', _restart)
      ..post('/games/<id>/surrender', _surrender)
      ..post('/games/<id>/leave', _leave)
      ..post('/games/<id>/reconnect', _reconnect)
      ..get('/ws', _webSocket);
    return const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_cors())
        .addHandler(router.call);
  }

  Future<Response> _create(Request request) async => _guardAsync(() async {
    final body = await _body(request);
    final game = service.createGame(
      _player(body),
      isPublic: body['isPublic'] as bool? ?? true,
    );
    return _json(game.toJson(), 201);
  });

  Future<Response> _join(Request request, String id) async =>
      _guardAsync(() async {
        final body = await _body(request);
        return _json(service.joinGame(id, _player(body)).toJson());
      });

  Future<Response> _joinInvite(Request request) async => _guardAsync(() async {
    final body = await _body(request);
    return _json(
      service.joinInvite(body['code'] as String, _player(body)).toJson(),
    );
  });

  Future<Response> _move(Request request, String id) async =>
      _guardAsync(() async {
        final body = await _body(request);
        final game = service.move(
          gameId: id,
          playerId: body['playerId'] as String,
          from: body['from'] as String,
          to: body['to'] as String,
          promotion: body['promotion'] as String? ?? 'q',
        );
        return _json(game.toJson());
      });

  Future<Response> _restart(Request request, String id) async =>
      _guardAsync(() async {
        final body = await _body(request);
        return _json(service.restart(id, body['playerId'] as String).toJson());
      });

  Response _activeGame(Request request, String id) =>
      _json(service.activeGameForPlayer(id)?.toJson());

  Future<Response> _surrender(Request request, String id) async => _guardAsync(
    () async {
      final body = await _body(request);
      return _json(service.surrender(id, body['playerId'] as String).toJson());
    },
  );

  Future<Response> _leave(Request request, String id) async =>
      _guardAsync(() async {
        final body = await _body(request);
        return _json(service.leave(id, body['playerId'] as String).toJson());
      });

  Future<Response> _reconnect(Request request, String id) async => _guardAsync(
    () async {
      final body = await _body(request);
      return _json(service.reconnect(id, body['playerId'] as String).toJson());
    },
  );

  FutureOr<Response> _webSocket(Request request) {
    final playerId = request.url.queryParameters['playerId'];
    if (playerId == null || playerId.isEmpty) {
      return _json({'error': 'playerId is required.'}, 400);
    }
    return webSocketHandler(
      (socket, protocol) => _socket(socket, protocol, playerId),
    )(request);
  }

  void _socket(WebSocketChannel socket, String? protocol, String playerId) {
    _connections[playerId] = (_connections[playerId] ?? 0) + 1;
    final activeGame = service.activeGameForPlayer(playerId);
    if (activeGame?.disconnectedPlayerId == playerId) {
      service.reconnect(activeGame!.id, playerId);
    }
    final subscription = service.events.listen((game) {
      socket.sink.add(
        jsonEncode({'type': 'game.updated', 'game': game.toJson()}),
      );
    });
    var closed = false;
    void disconnected() {
      if (closed) return;
      closed = true;
      subscription.cancel();
      final remaining = (_connections[playerId] ?? 1) - 1;
      if (remaining <= 0) {
        _connections.remove(playerId);
        service.disconnectPlayer(playerId);
      } else {
        _connections[playerId] = remaining;
      }
    }

    socket.stream.listen(
      (_) {},
      onDone: disconnected,
      onError: (_) => disconnected(),
    );
  }

  Player _player(Map<String, dynamic> body) => Player(
    id: body['playerId'] as String,
    name: body['name'] as String,
    rating: body['rating'] as int? ?? 1200,
  );
}

Future<Map<String, dynamic>> _body(Request request) async =>
    jsonDecode(await request.readAsString()) as Map<String, dynamic>;

Response _json(Object? body, [int status = 200]) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json'},
);

Response _guard(Response Function() action) {
  try {
    return action();
  } on GameException catch (error) {
    return _json({'error': error.message}, error.statusCode);
  } catch (_) {
    return _json({'error': 'Invalid request.'}, 400);
  }
}

Future<Response> _guardAsync(Future<Response> Function() action) async {
  try {
    return await action();
  } on GameException catch (error) {
    return _json({'error': error.message}, error.statusCode);
  } catch (_) {
    return _json({'error': 'Invalid request.'}, 400);
  }
}

Middleware _cors() =>
    (inner) => (request) async {
      final response = request.method == 'OPTIONS'
          ? _json(null, 204)
          : await inner(request);
      return response.change(
        headers: {
          'access-control-allow-origin': '*',
          'access-control-allow-methods': 'GET, POST, OPTIONS',
          'access-control-allow-headers': 'content-type',
        },
      );
    };
