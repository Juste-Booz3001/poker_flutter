import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../engine/poker_ffi.dart';
import '../engine/game_state.dart';
 
// Constantes de partie (modifiables via LobbyScreen)
const int kDefaultPlayers   = 4;
const int kDefaultChips     = 1000;
const int kDefaultSmallBlind = 25;
 
class GameProvider extends ChangeNotifier {
  final PokerEngine _engine = PokerEngine();
  GameState? _state;
  bool _loading = false;
 
  int _wins   = 0;
  int _losses = 0;
 
  // Mémorise les réglages de la dernière partie lancée, pour permettre de
  // "Recommencer" avec les mêmes paramètres sans repasser par le lobby.
  int _lastNumPlayers  = kDefaultPlayers;
  int _lastStartChips  = kDefaultChips;
  int _lastSmallBlind  = kDefaultSmallBlind;
 
  GameState? get state   => _state;
  bool       get loading => _loading;
  int        get wins    => _wins;
  int        get losses  => _losses;
 
  GameProvider() {
    _loadStats();
  }
 
  // -------------------------------------------------------------------------
  // API publique consommée par les écrans Flutter
  // -------------------------------------------------------------------------
 
  Future<void> newGame({
    int numPlayers  = kDefaultPlayers,
    int startChips  = kDefaultChips,
    int smallBlind  = kDefaultSmallBlind,
  }) async {
    _lastNumPlayers = numPlayers;
    _lastStartChips = startChips;
    _lastSmallBlind = smallBlind;
    await _run(() {
      _engine.newGame(numPlayers, startChips, smallBlind);
      _engine.startHand();
    });
  }
 
  /// Relance une partie avec les mêmes réglages que la dernière fois
  /// (nombre de joueurs, jetons de départ, blinds).
  Future<void> restartGame() => newGame(
        numPlayers: _lastNumPlayers,
        startChips: _lastStartChips,
        smallBlind: _lastSmallBlind,
      );
 
  /// Quitte la partie en cours et revient au lobby. Ne comptabilise pas la
  /// partie comme perdue/gagnée : c'est un simple abandon vers l'accueil.
  void returnToHome() {
    _state = null;
    notifyListeners();
  }
 
  Future<void> startNextHand() async {
    // Comptabilise le résultat avant de démarrer la suivante
    final prev = _state;
    if (prev?.gameOver == true) {
      final humanWon = prev!.players
          .where((p) => !p.isHuman)
          .every((p) => p.eliminated);
      if (humanWon) _wins++;
      else _losses++;
      await _saveStats();
    }
    await _run(() => _engine.startHand());
  }
 
  Future<void> fold()  => _action(PlayerAction.fold);
  Future<void> check() => _action(PlayerAction.check);
  Future<void> call()  => _action(PlayerAction.call);
  Future<void> raise(int amount) => _action(PlayerAction.raise, raiseToAmount: amount);
 
  // -------------------------------------------------------------------------
  // Privé
  // -------------------------------------------------------------------------
 
  Future<void> _action(PlayerAction action, {int raiseToAmount = 0}) =>
      _run(() => _engine.playerAction(action, raiseToAmount: raiseToAmount));
 
  // compute()/Isolate.spawn ne peut pas être utilisé ici : la closure passée
  // capture `this` (GameProvider, un ChangeNotifier rattaché à l'arbre de
  // widgets) et référence un Pointer<Void> FFI — aucun des deux n'est
  // "sendable" entre isolates. Le moteur C++ étant de toute façon très
  // rapide (quelques microsecondes par appel), on exécute directement sur
  // le thread UI : aucun risque de geler l'interface.
  Future<void> _run(void Function() nativeCall) async {
    _loading = true;
    notifyListeners();
 
    nativeCall();
    _refresh();
 
    _loading = false;
    notifyListeners();
  }
 
  void _refresh() {
    final json = _engine.getStateJson();
    _state = GameState.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }
 
  Future<void> _loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    _wins   = prefs.getInt('wins')   ?? 0;
    _losses = prefs.getInt('losses') ?? 0;
    notifyListeners();
  }
 
  Future<void> _saveStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('wins',   _wins);
    await prefs.setInt('losses', _losses);
  }
 
  @override
  void dispose() {
    _engine.dispose(); // libère le pointeur C++
    super.dispose();
  }
}








// import 'dart:convert';
// import 'package:flutter/foundation.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import '../engine/poker_ffi.dart';
// import '../engine/game_state.dart';

// // Constantes de partie (modifiables via LobbyScreen)
// const int kDefaultPlayers   = 4;
// const int kDefaultChips     = 1000;
// const int kDefaultSmallBlind = 25;

// class GameProvider extends ChangeNotifier {
//   final PokerEngine _engine = PokerEngine();
//   GameState? _state;
//   bool _loading = false;

//   int _wins   = 0;
//   int _losses = 0;

//   GameState? get state   => _state;
//   bool       get loading => _loading;
//   int        get wins    => _wins;
//   int        get losses  => _losses;

//   GameProvider() {
//     _loadStats();
//   }

//   // -------------------------------------------------------------------------
//   // API publique consommée par les écrans Flutter
//   // -------------------------------------------------------------------------

//   Future<void> newGame({
//     int numPlayers  = kDefaultPlayers,
//     int startChips  = kDefaultChips,
//     int smallBlind  = kDefaultSmallBlind,
//   }) async {
//     await _run(() {
//       _engine.newGame(numPlayers, startChips, smallBlind);
//       _engine.startHand();
//     });
//   }

//   Future<void> startNextHand() async {
//     // Comptabilise le résultat avant de démarrer la suivante
//     final prev = _state;
//     if (prev?.gameOver == true) {
//       final humanWon = prev!.players
//           .where((p) => !p.isHuman)
//           .every((p) => p.eliminated);
//       if (humanWon) _wins++;
//       else _losses++;
//       await _saveStats();
//     }
//     await _run(() => _engine.startHand());
//   }

//   Future<void> fold()  => _action(PlayerAction.fold);
//   Future<void> check() => _action(PlayerAction.check);
//   Future<void> call()  => _action(PlayerAction.call);
//   Future<void> raise(int amount) => _action(PlayerAction.raise, raiseToAmount: amount);

//   // -------------------------------------------------------------------------
//   // Privé
//   // -------------------------------------------------------------------------

//   Future<void> _action(PlayerAction action, {int raiseToAmount = 0}) =>
//       _run(() => _engine.playerAction(action, raiseToAmount: raiseToAmount));

//   // compute()/Isolate.spawn ne peut pas être utilisé ici : la closure passée
//   // capture `this` (GameProvider, un ChangeNotifier rattaché à l'arbre de
//   // widgets) et référence un Pointer<Void> FFI — aucun des deux n'est
//   // "sendable" entre isolates. Le moteur C++ étant de toute façon très
//   // rapide (quelques microsecondes par appel), on exécute directement sur
//   // le thread UI : aucun risque de geler l'interface.
//   Future<void> _run(void Function() nativeCall) async {
//     _loading = true;
//     notifyListeners();

//     nativeCall();
//     _refresh();

//     _loading = false;
//     notifyListeners();
//   }

//   void _refresh() {
//     final json = _engine.getStateJson();
//     _state = GameState.fromJson(jsonDecode(json) as Map<String, dynamic>);
//   }

//   Future<void> _loadStats() async {
//     final prefs = await SharedPreferences.getInstance();
//     _wins   = prefs.getInt('wins')   ?? 0;
//     _losses = prefs.getInt('losses') ?? 0;
//     notifyListeners();
//   }

//   Future<void> _saveStats() async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setInt('wins',   _wins);
//     await prefs.setInt('losses', _losses);
//   }

//   @override
//   void dispose() {
//     _engine.dispose(); // libère le pointeur C++
//     super.dispose();
//   }
// }









// import 'dart:convert';
// import 'package:flutter/foundation.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import '../engine/poker_ffi.dart';
// import '../engine/game_state.dart';

// // Constantes de partie (modifiables via LobbyScreen)
// const int kDefaultPlayers   = 4;
// const int kDefaultChips     = 1000;
// const int kDefaultSmallBlind = 25;

// class GameProvider extends ChangeNotifier {
//   final PokerEngine _engine = PokerEngine();
//   GameState? _state;
//   bool _loading = false;

//   int _wins   = 0;
//   int _losses = 0;

//   GameState? get state   => _state;
//   bool       get loading => _loading;
//   int        get wins    => _wins;
//   int        get losses  => _losses;

//   GameProvider() {
//     _loadStats();
//   }

//   // -------------------------------------------------------------------------
//   // API publique consommée par les écrans Flutter
//   // -------------------------------------------------------------------------

//   Future<void> newGame({
//     int numPlayers  = kDefaultPlayers,
//     int startChips  = kDefaultChips,
//     int smallBlind  = kDefaultSmallBlind,
//   }) async {
//     await _run(() {
//       _engine.newGame(numPlayers, startChips, smallBlind);
//       _engine.startHand();
//     });
//   }

//   Future<void> startNextHand() async {
//     // Comptabilise le résultat avant de démarrer la suivante
//     final prev = _state;
//     if (prev?.gameOver == true) {
//       final humanWon = prev!.players
//           .where((p) => !p.isHuman)
//           .every((p) => p.eliminated);
//       if (humanWon) _wins++;
//       else _losses++;
//       await _saveStats();
//     }
//     await _run(() => _engine.startHand());
//   }

//   Future<void> fold()  => _action(PlayerAction.fold);
//   Future<void> check() => _action(PlayerAction.check);
//   Future<void> call()  => _action(PlayerAction.call);
//   Future<void> raise(int amount) => _action(PlayerAction.raise, raiseToAmount: amount);

//   // -------------------------------------------------------------------------
//   // Privé
//   // -------------------------------------------------------------------------

//   Future<void> _action(PlayerAction action, {int raiseToAmount = 0}) =>
//       _run(() => _engine.playerAction(action, raiseToAmount: raiseToAmount));

//   Future<void> _run(void Function() nativeCall) async {
//     _loading = true;
//     notifyListeners();

//     // compute() isole l'appel natif du thread UI Flutter
//     // Note : dart:ffi sur Android fonctionne depuis n'importe quel Isolate
//     await compute(_runNative, nativeCall);
//     nativeCall(); // on réexécute sur le thread principal car compute() n'accède pas aux closures
//     _refresh();

//     _loading = false;
//     notifyListeners();
//   }

//   // Workaround : compute() ne supporte pas les closures capturant des objets FFI.
//   // On exécute directement sur le thread UI (acceptable car le moteur C++ est rapide).
//   Future<void> _runDirect(void Function() nativeCall) async {
//     _loading = true;
//     notifyListeners();
//     nativeCall();
//     _refresh();
//     _loading = false;
//     notifyListeners();
//   }

//   void _refresh() {
//     final json = _engine.getStateJson();
//     _state = GameState.fromJson(jsonDecode(json) as Map<String, dynamic>);
//   }

//   Future<void> _loadStats() async {
//     final prefs = await SharedPreferences.getInstance();
//     _wins   = prefs.getInt('wins')   ?? 0;
//     _losses = prefs.getInt('losses') ?? 0;
//     notifyListeners();
//   }

//   Future<void> _saveStats() async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setInt('wins',   _wins);
//     await prefs.setInt('losses', _losses);
//   }

//   @override
//   void dispose() {
//     _engine.dispose(); // libère le pointeur C++
//     super.dispose();
//   }
// }

// // Stub requis par compute() — non utilisé effectivement (voir _runDirect)
// Future<void> _runNative(void Function() fn) async {}

// // Extension simplifiée pour remplacer _run par _runDirect partout
// extension _DirectRun on GameProvider {
//   Future<void> action(void Function() fn) => _runDirect(fn);
// }
