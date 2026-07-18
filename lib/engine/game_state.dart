// =============================================================================
// Modèles Dart — reflètent la structure JSON de PokerGame::getStateJson()
// Parsing manuel avec dart:convert (pas de génération de code nécessaire).
// =============================================================================

class PlayerState {
  final int id;
  final String name;
  final bool isHuman;
  final int chips;
  final int bet;
  final bool folded;
  final bool allIn;
  final bool eliminated;
  final List<String> holeCards; // ex. ["AH","KD"] ou ["??","??"]

  const PlayerState({
    required this.id, required this.name, required this.isHuman,
    required this.chips, required this.bet, required this.folded,
    required this.allIn, required this.eliminated, required this.holeCards,
  });

  factory PlayerState.fromJson(Map<String, dynamic> j) => PlayerState(
    id: j['id'] as int, name: j['name'] as String, isHuman: j['isHuman'] as bool,
    chips: j['chips'] as int, bet: j['bet'] as int, folded: j['folded'] as bool,
    allIn: j['allIn'] as bool, eliminated: j['eliminated'] as bool,
    holeCards: List<String>.from(j['holeCards'] as List),
  );
}

class HandResult {
  final List<int> winners;
  final String handTypeLabel;
  final bool showdown;

  const HandResult({required this.winners, required this.handTypeLabel, required this.showdown});

  factory HandResult.fromJson(Map<String, dynamic> j) => HandResult(
    winners: List<int>.from(j['winners'] as List),
    handTypeLabel: j['handTypeLabel'] as String,
    showdown: j['showdown'] as bool,
  );
}

class GameState {
  final String phase;
  final int pot;
  final List<String> communityCards;
  final List<PlayerState> players;
  final int currentPlayerIndex;
  final int toCall;
  final int minRaiseTo;
  final int dealerIndex;
  final int smallBlind;
  final int bigBlind;
  final int handNumber;
  final bool isHumanTurn;
  final bool gameOver;
  final HandResult? handResult;
  final List<String> log;

  const GameState({
    required this.phase, required this.pot, required this.communityCards,
    required this.players, required this.currentPlayerIndex, required this.toCall,
    required this.minRaiseTo, required this.dealerIndex, required this.smallBlind,
    required this.bigBlind, required this.handNumber, required this.isHumanTurn,
    required this.gameOver, required this.handResult, required this.log,
  });

  factory GameState.fromJson(Map<String, dynamic> j) {
    final hr = j['handResult'];
    return GameState(
      phase: j['phase'] as String,
      pot: j['pot'] as int,
      communityCards: List<String>.from(j['communityCards'] as List),
      players: (j['players'] as List).map((e) => PlayerState.fromJson(e as Map<String, dynamic>)).toList(),
      currentPlayerIndex: j['currentPlayerIndex'] as int,
      toCall: j['toCall'] as int,
      minRaiseTo: j['minRaiseTo'] as int,
      dealerIndex: j['dealerIndex'] as int,
      smallBlind: j['smallBlind'] as int,
      bigBlind: j['bigBlind'] as int,
      handNumber: j['handNumber'] as int,
      isHumanTurn: j['isHumanTurn'] as bool,
      gameOver: j['gameOver'] as bool,
      handResult: hr != null ? HandResult.fromJson(hr as Map<String, dynamic>) : null,
      log: List<String>.from(j['log'] as List),
    );
  }

  PlayerState? get humanPlayer => players.where((p) => p.isHuman).firstOrNull;

  String get phaseLabel => switch (phase) {
    'PREFLOP'   => 'Pré-Flop',
    'FLOP'      => 'Flop',
    'TURN'      => 'Turn',
    'RIVER'     => 'River',
    'HAND_OVER' => 'Main terminée',
    _           => '',
  };
}
