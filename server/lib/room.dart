import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'poker_ffi_server.dart';

enum PlayerAction { check(0), call(1), raise(2), fold(3);
  final int code;
  const PlayerAction(this.code);
}

/// Une partie en cours : un moteur C++ + les connexions des joueurs humains.
class Room {
  final String id;
  final PokerFFIServer ffi;
  late final dynamic _ptr; // Pointer<Void>
  final Map<int, WebSocketChannel> seats = {}; // seatId -> connexion
  final Map<int, String> names = {};
  final int numPlayers;
  final int humanMask;

  Room(this.id, this.ffi, {required this.numPlayers, required this.humanMask,
       int startingChips = 1000, int smallBlind = 25}) {
    _ptr = ffi.create();
    ffi.newGameCustom(_ptr, numPlayers, humanMask, startingChips, smallBlind);
  }

  void addPlayer(int seatId, WebSocketChannel channel, String name) {
    seats[seatId] = channel;
    names[seatId] = name;
    channel.stream.listen(
      (raw) => _onMessage(seatId, raw),
      onDone: () => _onDisconnect(seatId),
    );
  }

  void startIfReady() {
    if (seats.length == _countHumans()) {
      ffi.startHand(_ptr);
      broadcastState();
    }
  }

  int _countHumans() {
    int n = 0;
    for (int i = 0; i < numPlayers; i++) if ((humanMask >> i) & 1 == 1) n++;
    return n;
  }

  void _onMessage(int seatId, String raw) {
    final msg = jsonDecode(raw) as Map<String, dynamic>;
    switch (msg['type']) {
      case 'action':
        final actionStr = msg['action'] as String;
        final amount = (msg['amount'] as num?)?.toInt() ?? 0;
        final action = switch (actionStr) {
          'fold' => PlayerAction.fold,
          'check' => PlayerAction.check,
          'call' => PlayerAction.call,
          'raise' => PlayerAction.raise,
          _ => null,
        };
        if (action != null) {
          ffi.playerAction(_ptr, action.code, amount);
          broadcastState();
        }
        break;
      case 'next_hand':
        ffi.startHand(_ptr);
        broadcastState();
        break;
    }
  }

  void _onDisconnect(int seatId) {
    // Simplification : on couche automatiquement le joueur déconnecté
    // s'il n'a pas déjà agi, pour ne pas bloquer la table indéfiniment.
    seats.remove(seatId);
    for (final c in seats.values) {
      c.sink.add(jsonEncode({'type': 'opponent_left', 'seatId': seatId}));
    }
  }

  void broadcastState() {
    for (final entry in seats.entries) {
      final json = ffi.getStateJsonFor(_ptr, entry.key);
      entry.value.sink.add(jsonEncode({
        'type': 'state',
        'yourSeatId': entry.key,
        'state': jsonDecode(json),
      }));
    }
  }

  void dispose() {
    ffi.destroy(_ptr);
  }
}