// =============================================================================
// poker_ffi.cpp — API C exposée à Dart via dart:ffi
//
// Différence clé vs la version JNI (Android/Kotlin) :
//   - Pas de JNIEnv*, pas de jobject, pas de JavaVM
//   - Fonctions extern "C" pures : Dart charge le .so directement
//     via DynamicLibrary.open('libpoker_native.so')
//   - Le JSON est copié dans un buffer statique : Dart doit le consommer
//     immédiatement (avant le prochain appel à poker_get_state_json /
//     poker_get_state_json_for). C'est suffisant côté client car Flutter
//     tourne sur un seul thread Dart, et côté serveur car chaque room y
//     accède de façon séquentielle sur le même isolate.
//
// Mode en ligne : deux nouvelles fonctions exportées, utilisées par le
// serveur (voir server/lib/poker_ffi_server.dart) :
//   - poker_new_game_custom : comme poker_new_game mais avec un masque de
//     bits pour choisir précisément quels sièges sont humains.
//   - poker_get_state_json_for : comme poker_get_state_json mais personnalise
//     la révélation des cartes pour un joueur (viewerId) donné.
// Les fonctions existantes ne changent pas de signature : le client Flutter
// local (mode solo) continue de fonctionner sans aucune modification.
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

// humanMask : bit i = 1 si le siège i est humain, 0 si bot.
// Utilisé exclusivement par le serveur en ligne pour créer une table avec
// plusieurs sièges humains simultanés.
__attribute__((visibility("default")))
void poker_new_game_custom(void* game, int numPlayers, int humanMask, int startingChips, int smallBlind) {
    static_cast<poker::PokerGame*>(game)->newGameCustom(numPlayers, humanMask, startingChips, smallBlind);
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
// Mode solo (client local) : révélation basée sur isHuman, comme avant.
__attribute__((visibility("default")))
const char* poker_get_state_json(void* game) {
    g_json_buffer = static_cast<poker::PokerGame*>(game)->getStateJson();
    return g_json_buffer.c_str();
}

// Variante pour le mode en ligne : viewerId détermine quelles cartes sont
// révélées. Le serveur appelle cette fonction une fois par joueur connecté
// à la room, avec son propre id, et lui envoie le JSON obtenu.
__attribute__((visibility("default")))
const char* poker_get_state_json_for(void* game, int viewerId) {
    g_json_buffer = static_cast<poker::PokerGame*>(game)->getStateJson(viewerId);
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








// // =============================================================================
// // poker_ffi.cpp — API C exposée à Dart via dart:ffi
// //
// // Différence clé vs la version JNI (Android/Kotlin) :
// //   - Pas de JNIEnv*, pas de jobject, pas de JavaVM
// //   - Fonctions extern "C" pures : Dart charge le .so directement
// //     via DynamicLibrary.open('libpoker_native.so')
// //   - Le JSON est copié dans un buffer statique : Dart doit le consommer
// //     immédiatement (avant le prochain appel à poker_get_state_json).
// //     C'est suffisant car Flutter tourne sur un seul thread Dart.
// // =============================================================================

// #include "poker_engine.h"
// #include <cstring>

// // Buffer statique pour le JSON retourné à Dart.
// // Dart copie immédiatement la chaîne via Pointer<Utf8>.toDartString()
// // donc la durée de vie du buffer n'est pas un problème.
// static std::string g_json_buffer;

// extern "C" {

// __attribute__((visibility("default")))
// void* poker_create() {
//     return new poker::PokerGame();
// }

// __attribute__((visibility("default")))
// void poker_destroy(void* game) {
//     delete static_cast<poker::PokerGame*>(game);
// }

// __attribute__((visibility("default")))
// void poker_new_game(void* game, int numPlayers, int startingChips, int smallBlind) {
//     static_cast<poker::PokerGame*>(game)->newGame(numPlayers, startingChips, smallBlind);
// }

// __attribute__((visibility("default")))
// void poker_start_hand(void* game) {
//     static_cast<poker::PokerGame*>(game)->startHand();
// }

// // action : 0=CHECK, 1=CALL, 2=RAISE, 3=FOLD  (même ordre que ActionType)
// __attribute__((visibility("default")))
// void poker_player_action(void* game, int action, int raiseToAmount) {
//     static_cast<poker::PokerGame*>(game)->playerAction(
//         static_cast<poker::ActionType>(action), raiseToAmount
//     );
// }

// // Retourne un pointeur sur le buffer statique g_json_buffer.
// // Dart doit appeler .toDartString() immédiatement, avant le prochain appel.
// __attribute__((visibility("default")))
// const char* poker_get_state_json(void* game) {
//     g_json_buffer = static_cast<poker::PokerGame*>(game)->getStateJson();
//     return g_json_buffer.c_str();
// }

// __attribute__((visibility("default")))
// int poker_is_hand_over(void* game) {
//     return static_cast<poker::PokerGame*>(game)->isHandOver() ? 1 : 0;
// }

// __attribute__((visibility("default")))
// int poker_is_game_over(void* game) {
//     return static_cast<poker::PokerGame*>(game)->isGameOver() ? 1 : 0;
// }

// } // extern "C"
