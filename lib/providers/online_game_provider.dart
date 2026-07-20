import 'package:flutter/foundation.dart';
import '../engine/online_client.dart';
import '../engine/game_state.dart';

enum OnlineStatus { idle, connecting, queued, playing, disconnected }

class OnlineGameProvider extends ChangeNotifier {
  final OnlineClient _client = OnlineClient();
  OnlineStatus status = OnlineStatus.idle;
  GameState? state;
  int? mySeatId;
  String? roomId;

  bool get isMyTurn => state != null && mySeatId != null
      && state!.currentPlayerIndex == mySeatId && state!.phase != 'HAND_OVER';

  void connectAndQueue(String serverUrl, String playerName) {
    status = OnlineStatus.connecting;
    notifyListeners();

    _client.connect(serverUrl);
    _client.messages.listen(_onMessage);
    _client.joinQueue(playerName);
  }

  void _onMessage(Map<String, dynamic> msg) {
    switch (msg['type']) {
      case 'queued':
        status = OnlineStatus.queued;
        break;
      case 'match_found':
        roomId = msg['roomId'] as String;
        mySeatId = msg['seatId'] as int;
        status = OnlineStatus.playing;
        break;
      case 'state':
        state = GameState.fromJson(msg['state'] as Map<String, dynamic>);
        break;
      case 'opponent_left':
        // Le siège quitté reste visible comme "éliminé/déconnecté" côté
        // affichage — libre à toi d'afficher un toast ici.
        break;
      case 'disconnected':
        status = OnlineStatus.disconnected;
        break;
    }
    notifyListeners();
  }

  void fold()  => _client.sendAction('fold');
  void check() => _client.sendAction('check');
  void call()  => _client.sendAction('call');
  void raise(int amount) => _client.sendAction('raise', amount: amount);
  void nextHand() => _client.requestNextHand();

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }
}