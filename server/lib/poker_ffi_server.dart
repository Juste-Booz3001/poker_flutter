import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef _CreateNative  = Pointer<Void> Function();
typedef _VoidPtrNative = Void Function(Pointer<Void>);
typedef _NewGameCustomNative = Void Function(Pointer<Void>, Int32, Int32, Int32, Int32);
typedef _ActionNative  = Void Function(Pointer<Void>, Int32, Int32);
typedef _JsonForNative = Pointer<Utf8> Function(Pointer<Void>, Int32);
typedef _IntNative     = Int32 Function(Pointer<Void>);

typedef _Create  = Pointer<Void> Function();
typedef _VoidPtr = void Function(Pointer<Void>);
typedef _NewGameCustom = void Function(Pointer<Void>, int, int, int, int);
typedef _Action  = void Function(Pointer<Void>, int, int);
typedef _JsonFor = Pointer<Utf8> Function(Pointer<Void>, int);
typedef _IntFn   = int Function(Pointer<Void>);

class PokerFFIServer {
  late final _Create _create;
  late final _VoidPtr _destroy;
  late final _NewGameCustom _newGameCustom;
  late final _VoidPtr _startHand;
  late final _Action _playerAction;
  late final _JsonFor _getStateJsonFor;
  late final _IntFn _isHandOver;
  late final _IntFn _isGameOver;

  PokerFFIServer(String soPath) {
    final lib = DynamicLibrary.open(soPath);
    _create          = lib.lookupFunction<_CreateNative, _Create>('poker_create');
    _destroy         = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_destroy');
    _newGameCustom   = lib.lookupFunction<_NewGameCustomNative, _NewGameCustom>('poker_new_game_custom');
    _startHand       = lib.lookupFunction<_VoidPtrNative, _VoidPtr>('poker_start_hand');
    _playerAction    = lib.lookupFunction<_ActionNative, _Action>('poker_player_action');
    _getStateJsonFor = lib.lookupFunction<_JsonForNative, _JsonFor>('poker_get_state_json_for');
    _isHandOver      = lib.lookupFunction<_IntNative, _IntFn>('poker_is_hand_over');
    _isGameOver      = lib.lookupFunction<_IntNative, _IntFn>('poker_is_game_over');
  }

  Pointer<Void> create() => _create();
  void destroy(Pointer<Void> p) => _destroy(p);
  void newGameCustom(Pointer<Void> p, int n, int mask, int chips, int sb) =>
      _newGameCustom(p, n, mask, chips, sb);
  void startHand(Pointer<Void> p) => _startHand(p);
  void playerAction(Pointer<Void> p, int a, int r) => _playerAction(p, a, r);
  String getStateJsonFor(Pointer<Void> p, int viewerId) =>
      _getStateJsonFor(p, viewerId).toDartString();
  bool isHandOver(Pointer<Void> p) => _isHandOver(p) != 0;
  bool isGameOver(Pointer<Void> p) => _isGameOver(p) != 0;
}