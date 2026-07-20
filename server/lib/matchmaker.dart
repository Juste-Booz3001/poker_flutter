import 'dart:async';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'room.dart';
import 'poker_ffi_server.dart';

/// File d'attente publique très simple : dès qu'on a >= minPlayers en
/// attente, ou qu'un délai s'écoule avec au moins 2 joueurs, on démarre
/// une table (complétée par des bots si besoin).
class Matchmaker {
  final PokerFFIServer ffi;
  final int tableSize;       // ex. 4 sièges
  final Duration maxWait;
  final _uuid = const Uuid();
  final List<_Waiting> _queue = [];
  Timer? _timer;

  Matchmaker(this.ffi, {this.tableSize = 4, this.maxWait = const Duration(seconds: 15)});

  void enqueue(WebSocketChannel channel, String name) {
    _queue.add(_Waiting(channel, name));
    channel.sink.add('{"type":"queued"}');
    _timer ??= Timer(maxWait, _flush);
    if (_queue.length >= tableSize) _flush();
  }

  void _flush() {
    _timer?.cancel();
    _timer = null;
    if (_queue.isEmpty) return;

    final taken = _queue.take(tableSize).toList();
    _queue.removeRange(0, taken.length);

    final numHumans = taken.length;
    final numPlayers = numHumans < 2 ? 2 : numHumans; // min 2 sièges
    // Bit i à 1 pour chaque siège humain (les premiers sièges).
    int humanMask = 0;
    for (int i = 0; i < numHumans; i++) humanMask |= (1 << i);

    final room = Room(_uuid.v4(), ffi,
        numPlayers: numPlayers, humanMask: humanMask);

    for (int i = 0; i < taken.length; i++) {
      room.addPlayer(i, taken[i].channel, taken[i].name);
      taken[i].channel.sink.add(
        '{"type":"match_found","roomId":"${room.id}","seatId":$i}');
    }
    room.startIfReady();
  }
}

class _Waiting {
  final WebSocketChannel channel;
  final String name;
  _Waiting(this.channel, this.name);
}