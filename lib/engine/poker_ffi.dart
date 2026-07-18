import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

// --- Typedefs côté C (types natifs) ---
typedef _CreateNative  = Pointer<Void> Function();
typedef _VoidPtrNative = Void Function(Pointer<Void>);
typedef _NewGameNative = Void Function(Pointer<Void>, Int32, Int32, Int32);
typedef _ActionNative  = Void Function(Pointer<Void>, Int32, Int32);
typedef _JsonNative    = Pointer<Utf8> Function(Pointer<Void>);
typedef _IntNative     = Int32 Function(Pointer<Void>);

// --- Typedefs côté Dart (types Dart après conversion) ---
typedef _Create  = Pointer<Void> Function();
typedef _VoidPtr = void Function(Pointer<Void>);
typedef _NewGame = void Function(Pointer<Void>, int, int, int);
typedef _Action  = void Function(Pointer<Void>, int, int);
typedef _Json    = Pointer<Utf8> Function(Pointer<Void>);
typedef _IntFn   = int Function(Pointer<Void>);

class PokerFFI {
  late final _Create        _create;
  late final _VoidPtr       _destroy;
  late final _NewGame       _newGame;
  late final _VoidPtr       _startHand;
  late final _Action        _playerAction;
  late final _Json          _getStateJson;
  late final _IntFn         _isHandOver;
  late final _IntFn         _isGameOver;

  PokerFFI() {
    // ── Chargement de la lib native selon la plateforme ──────────────────────
    final DynamicLibrary lib;

    if (Platform.isAndroid) {
      // Android : le .so est dans le APK, chargé par son nom seul
      lib = DynamicLibrary.open('libpoker_native.so');
    } else if (Platform.isLinux) {
      // Linux desktop : le .so est copié à côté de l'exécutable Flutter
      // par le bloc install() dans linux/CMakeLists.txt.
      // On utilise le chemin absolu via Platform.resolvedExecutable pour
      // être robuste que l'app soit lancée via `flutter run` ou directement.
      final execDir = File(Platform.resolvedExecutable).parent.path;
      lib = DynamicLibrary.open('$execDir/lib/libpoker_native.so');
    } else {
      // Fallback (macOS, Windows, tests unitaires Dart)
      lib = DynamicLibrary.process();
    }
    // ─────────────────────────────────────────────────────────────────────────

    _create       = lib.lookupFunction<_CreateNative,  _Create> ('poker_create');
    _destroy      = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_destroy');
    _newGame      = lib.lookupFunction<_NewGameNative, _NewGame>('poker_new_game');
    _startHand    = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_start_hand');
    _playerAction = lib.lookupFunction<_ActionNative,  _Action> ('poker_player_action');
    _getStateJson = lib.lookupFunction<_JsonNative,    _Json>   ('poker_get_state_json');
    _isHandOver   = lib.lookupFunction<_IntNative,     _IntFn>  ('poker_is_hand_over');
    _isGameOver   = lib.lookupFunction<_IntNative,     _IntFn>  ('poker_is_game_over');
  }

  Pointer<Void> create()                                      => _create();
  void          destroy(Pointer<Void> p)                      => _destroy(p);
  void          newGame(Pointer<Void> p, int n, int c, int b) => _newGame(p, n, c, b);
  void          startHand(Pointer<Void> p)                    => _startHand(p);
  void          playerAction(Pointer<Void> p, int a, int r)   => _playerAction(p, a, r);
  bool          isHandOver(Pointer<Void> p)                   => _isHandOver(p) != 0;
  bool          isGameOver(Pointer<Void> p)                   => _isGameOver(p) != 0;

  String getStateJson(Pointer<Void> p) => _getStateJson(p).toDartString();
}

class PokerEngine {
  static final PokerFFI _ffi = PokerFFI();
  late Pointer<Void> _ptr;

  PokerEngine() {
    _ptr = _ffi.create();
  }

  void newGame(int numPlayers, int startingChips, int smallBlind) =>
      _ffi.newGame(_ptr, numPlayers, startingChips, smallBlind);

  void startHand() => _ffi.startHand(_ptr);

  void playerAction(PlayerAction action, {int raiseToAmount = 0}) =>
      _ffi.playerAction(_ptr, action.code, raiseToAmount);

  String getStateJson() => _ffi.getStateJson(_ptr);

  bool get isHandOver => _ffi.isHandOver(_ptr);
  bool get isGameOver => _ffi.isGameOver(_ptr);

  void dispose() {
    _ffi.destroy(_ptr);
    _ptr = nullptr;
  }
}

enum PlayerAction {
  check(0),
  call(1),
  raise(2),
  fold(3);

  final int code;
  const PlayerAction(this.code);
}




// import 'dart:ffi';
// import 'dart:io';
// import 'package:ffi/ffi.dart';

// // =============================================================================
// // Bindings dart:ffi vers libpoker_native.so
// //
// // Différence clé vs la version JNI/Kotlin :
// //   - Pas de System.loadLibrary ni de déclarations `external fun`
// //   - DynamicLibrary.open() charge directement le .so
// //   - Les types C sont représentés par Pointer<Void>, Int32, Pointer<Utf8>
// //   - Dart n'a pas besoin de connaître la structure interne du C++,
// //     seulement les signatures des fonctions C exportées par poker_ffi.cpp
// // =============================================================================

// // --- Typedefs côté C (types natifs) ---
// typedef _CreateNative  = Pointer<Void> Function();
// typedef _VoidPtrNative = Void Function(Pointer<Void>);
// typedef _NewGameNative = Void Function(Pointer<Void>, Int32, Int32, Int32);
// typedef _ActionNative  = Void Function(Pointer<Void>, Int32, Int32);
// typedef _JsonNative    = Pointer<Utf8> Function(Pointer<Void>);
// typedef _IntNative     = Int32 Function(Pointer<Void>);

// // --- Typedefs côté Dart (types Dart après conversion) ---
// typedef _Create  = Pointer<Void> Function();
// typedef _VoidPtr = void Function(Pointer<Void>);
// typedef _NewGame = void Function(Pointer<Void>, int, int, int);
// typedef _Action  = void Function(Pointer<Void>, int, int);
// typedef _Json    = Pointer<Utf8> Function(Pointer<Void>);
// typedef _IntFn   = int Function(Pointer<Void>);

// /// Charge libpoker_native.so et expose les 7 fonctions C de poker_ffi.cpp.
// /// Instancier une seule fois (singleton via PokerEngine).
// class PokerFFI {
//   late final _Create        _create;
//   late final _VoidPtr       _destroy;
//   late final _NewGame       _newGame;
//   late final _VoidPtr       _startHand;
//   late final _Action        _playerAction;
//   late final _Json          _getStateJson;
//   late final _IntFn         _isHandOver;
//   late final _IntFn         _isGameOver;

//   PokerFFI() {
//     final lib = Platform.isAndroid
//         ? DynamicLibrary.open('libpoker_native.so')
//         : DynamicLibrary.process(); // fallback (desktop tests)

//     _create       = lib.lookupFunction<_CreateNative,  _Create> ('poker_create');
//     _destroy      = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_destroy');
//     _newGame      = lib.lookupFunction<_NewGameNative, _NewGame>('poker_new_game');
//     _startHand    = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_start_hand');
//     _playerAction = lib.lookupFunction<_ActionNative,  _Action> ('poker_player_action');
//     _getStateJson = lib.lookupFunction<_JsonNative,    _Json>   ('poker_get_state_json');
//     _isHandOver   = lib.lookupFunction<_IntNative,     _IntFn>  ('poker_is_hand_over');
//     _isGameOver   = lib.lookupFunction<_IntNative,     _IntFn>  ('poker_is_game_over');
//   }

//   Pointer<Void> create()                                     => _create();
//   void          destroy(Pointer<Void> p)                     => _destroy(p);
//   void          newGame(Pointer<Void> p, int n, int c, int b)=> _newGame(p, n, c, b);
//   void          startHand(Pointer<Void> p)                   => _startHand(p);
//   void          playerAction(Pointer<Void> p, int a, int r)  => _playerAction(p, a, r);
//   bool          isHandOver(Pointer<Void> p)                  => _isHandOver(p) != 0;
//   bool          isGameOver(Pointer<Void> p)                  => _isGameOver(p) != 0;

//   /// Lit le JSON C++ et le retourne immédiatement en String Dart.
//   /// Le buffer C statique est valide jusqu'au prochain appel — on copie tout de suite.
//   String getStateJson(Pointer<Void> p) => _getStateJson(p).toDartString();
// }

// /// Façade de haut niveau : gère le cycle de vie du pointeur C++.
// /// À instancier dans le Provider, à disposer dans dispose().
// class PokerEngine {
//   static final PokerFFI _ffi = PokerFFI();
//   late Pointer<Void> _ptr;

//   PokerEngine() {
//     _ptr = _ffi.create();
//   }

//   void newGame(int numPlayers, int startingChips, int smallBlind) =>
//       _ffi.newGame(_ptr, numPlayers, startingChips, smallBlind);

//   void startHand() => _ffi.startHand(_ptr);

//   void playerAction(PlayerAction action, {int raiseToAmount = 0}) =>
//       _ffi.playerAction(_ptr, action.code, raiseToAmount);

//   String getStateJson() => _ffi.getStateJson(_ptr);

//   bool get isHandOver => _ffi.isHandOver(_ptr);
//   bool get isGameOver => _ffi.isGameOver(_ptr);

//   /// Libère la mémoire C++. Appeler depuis Provider.dispose().
//   void dispose() {
//     _ffi.destroy(_ptr);
//     _ptr = nullptr;
//   }
// }

// /// Action du joueur humain — reflète ActionType du C++ (même ordre ordinal).
// enum PlayerAction {
//   check(0),
//   call(1),
//   raise(2),
//   fold(3);

//   final int code;
//   const PlayerAction(this.code);
// }
