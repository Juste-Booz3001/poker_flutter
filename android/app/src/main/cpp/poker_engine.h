#pragma once
#include <string>
#include <vector>
#include <random>

namespace poker {

enum class Phase { NOT_STARTED, PREFLOP, FLOP, TURN, RIVER, HAND_OVER };
enum class ActionType { CHECK, CALL, RAISE, FOLD };

struct Player {
    int id = 0; std::string name; bool isHuman = false;
    int chips = 0; int currentBet = 0;
    bool folded = false; bool allIn = false; bool eliminated = false;
    std::vector<int> holeCards;
};

class PokerGame {
public:
    PokerGame();

    // ── Mode solo (existant, inchangé) ──────────────────────────────────────
    void newGame(int numPlayers, int startingChips, int smallBlind);

    // ── Mode en ligne (nouveau) ──────────────────────────────────────────────
    // humanMask : bit i = 1 si le siège i est contrôlé par un humain connecté,
    // 0 si c'est un bot. Ex. humanMask = 0b0011 -> sièges 0 et 1 humains,
    // les autres bots. Les sièges humains sont numérotés à partir de 0 et
    // reçoivent le nom "Joueur N", les sièges bots gardent "Bot N".
    void newGameCustom(int numPlayers, int humanMask, int startingChips, int smallBlindIn);

    void startHand();
    void playerAction(ActionType action, int raiseToAmount);

    // viewerId = id du joueur qui demande l'état :
    //   - ses propres cartes sont toujours révélées
    //   - celles des autres restent cachées, sauf au showdown s'ils n'ont
    //     pas couché
    // viewerId = -1 (valeur par défaut) conserve l'ANCIEN comportement basé
    // sur isHuman — c'est ce qu'utilise le mode solo existant, donc aucune
    // régression : tu n'as rien à changer côté client Flutter local.
    std::string getStateJson(int viewerId = -1) const;

    bool isHumanTurn() const;
    bool isHandOver() const;
    bool isGameOver() const;
private:
    void resetDeck(); void shuffleDeck(); int drawCard();
    void postBlinds(); void dealHoleCards(); void dealCommunity(int count);
    void resetBettingRound(); bool isBettingRoundComplete() const;
    void advanceToNextPhase(); void resolveShowdown();
    void awardPotToSinglePlayer(int winnerIndex, const std::string& reason);
    void commitChips(Player& p, int amount);
    int nextSeatIndex(int from, bool skipFolded, bool skipAllIn) const;
    int countNonFolded() const; int countActiveBettors() const; int countEligiblePlayers() const;
    void runGameLoop(); void processBotAction(int idx);
    int evaluateHoleCardStrength(const Player& p) const;
    std::vector<Player> players; std::vector<int> deck; size_t deckPos = 0;
    mutable std::mt19937 rng; std::vector<int> community;
    int pot = 0; int currentRoundBet = 0; int smallBlind = 0; int bigBlind = 0;
    int dealerIndex = 0; int currentPlayerIndex = 0;
    std::vector<bool> actedThisRound; Phase phase = Phase::NOT_STARTED; int handNumber = 0;
    std::vector<std::string> log;
    std::vector<int> lastWinners; std::string lastHandTypeLabel;
    bool lastWasShowdown = false; bool hasLastResult = false;
};

} // namespace poker




// #pragma once
// #include <string>
// #include <vector>
// #include <random>

// namespace poker {

// enum class Phase { NOT_STARTED, PREFLOP, FLOP, TURN, RIVER, HAND_OVER };
// enum class ActionType { CHECK, CALL, RAISE, FOLD };

// struct Player {
//     int id = 0; std::string name; bool isHuman = false;
//     int chips = 0; int currentBet = 0;
//     bool folded = false; bool allIn = false; bool eliminated = false;
//     std::vector<int> holeCards;
// };

// class PokerGame {
// public:
//     PokerGame();
//     void newGame(int numPlayers, int startingChips, int smallBlind);
//     void startHand();
//     void playerAction(ActionType action, int raiseToAmount);
//     std::string getStateJson() const;
//     bool isHumanTurn() const;
//     bool isHandOver() const;
//     bool isGameOver() const;
// private:
//     void resetDeck(); void shuffleDeck(); int drawCard();
//     void postBlinds(); void dealHoleCards(); void dealCommunity(int count);
//     void resetBettingRound(); bool isBettingRoundComplete() const;
//     void advanceToNextPhase(); void resolveShowdown();
//     void awardPotToSinglePlayer(int winnerIndex, const std::string& reason);
//     void commitChips(Player& p, int amount);
//     int nextSeatIndex(int from, bool skipFolded, bool skipAllIn) const;
//     int countNonFolded() const; int countActiveBettors() const; int countEligiblePlayers() const;
//     void runGameLoop(); void processBotAction(int idx);
//     int evaluateHoleCardStrength(const Player& p) const;
//     std::vector<Player> players; std::vector<int> deck; size_t deckPos = 0;
//     mutable std::mt19937 rng; std::vector<int> community;
//     int pot = 0; int currentRoundBet = 0; int smallBlind = 0; int bigBlind = 0;
//     int dealerIndex = 0; int currentPlayerIndex = 0;
//     std::vector<bool> actedThisRound; Phase phase = Phase::NOT_STARTED; int handNumber = 0;
//     std::vector<std::string> log;
//     std::vector<int> lastWinners; std::string lastHandTypeLabel;
//     bool lastWasShowdown = false; bool hasLastResult = false;
// };

// } // namespace poker
