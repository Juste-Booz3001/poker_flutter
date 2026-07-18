// =============================================================================
// poker_ffi.cpp — API C exposée à Dart via dart:ffi
//
// Différence clé vs la version JNI (Android/Kotlin) :
//   - Pas de JNIEnv*, pas de jobject, pas de JavaVM
//   - Fonctions extern "C" pures : Dart charge le .so directement
//     via DynamicLibrary.open('libpoker_native.so')
//   - Le JSON est copié dans un buffer statique : Dart doit le consommer
//     immédiatement (avant le prochain appel à poker_get_state_json).
//     C'est suffisant car Flutter tourne sur un seul thread Dart.
// =============================================================================

#include "poker_engine.h"
#include <cstring>

// Buffer statique pour le JSON retourné à Dart.
// Dart copie immédiatement la chaîne via Pointer<Utf8>.toDartString()
// donc la durée de vie du buffer n'est pas un problème.
static std::string g_json_buffer;

extern "C" {

__attribute__((visibility("default")))
void* poker_create() {
    return new poker::PokerGame();
}

__attribute__((visibility("default")))
void poker_destroy(void* game) {
    delete static_cast<poker::PokerGame*>(game);
}

__attribute__((visibility("default")))
void poker_new_game(void* game, int numPlayers, int startingChips, int smallBlind) {
    static_cast<poker::PokerGame*>(game)->newGame(numPlayers, startingChips, smallBlind);
}

__attribute__((visibility("default")))
void poker_start_hand(void* game) {
    static_cast<poker::PokerGame*>(game)->startHand();
}

// action : 0=CHECK, 1=CALL, 2=RAISE, 3=FOLD  (même ordre que ActionType)
__attribute__((visibility("default")))
void poker_player_action(void* game, int action, int raiseToAmount) {
    static_cast<poker::PokerGame*>(game)->playerAction(
        static_cast<poker::ActionType>(action), raiseToAmount
    );
}

// Retourne un pointeur sur le buffer statique g_json_buffer.
// Dart doit appeler .toDartString() immédiatement, avant le prochain appel.
__attribute__((visibility("default")))
const char* poker_get_state_json(void* game) {
    g_json_buffer = static_cast<poker::PokerGame*>(game)->getStateJson();
    return g_json_buffer.c_str();
}

__attribute__((visibility("default")))
int poker_is_hand_over(void* game) {
    return static_cast<poker::PokerGame*>(game)->isHandOver() ? 1 : 0;
}

__attribute__((visibility("default")))
int poker_is_game_over(void* game) {
    return static_cast<poker::PokerGame*>(game)->isGameOver() ? 1 : 0;
}

} // extern "C"
