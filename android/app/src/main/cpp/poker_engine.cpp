// =============================================================================
// poker_engine.cpp — Implémentation du moteur de jeu poker::PokerGame
//
// Encodage des cartes : entier 0..51
//   rang  = (carte % 13) + 2   -> 2..14 (14 = As)
//   couleur = carte / 13        -> 0..3 (Coeur, Carreau, Trèfle, Pique)
//
// Limitations connues (choix assumés pour garder le moteur simple et robuste) :
//   - Pas de side pots : un seul pot commun. En cas de tapis (all-in) à des
//     montants différents entre plusieurs joueurs, la répartition n'est pas
//     strictement exacte (cas rare en partie à faible nombre de joueurs, mais
//     à garder en tête si tu veux un moteur "tournoi" strict plus tard).
//   - IA des bots volontairement simple : check/call/fold selon la force de
//     leur main, avec une seule relance possible par bot et par street pour
//     éviter toute guerre de relances infinie.
// =============================================================================

#include "poker_engine.h"

#include <algorithm>
#include <map>
#include <sstream>
#include <stdexcept>

namespace poker {

namespace {

// ---- Aides carte -----------------------------------------------------------
inline int rankOf(int card) { return (card % 13) + 2; } // 2..14
inline int suitOf(int card) { return card / 13; }        // 0..3

std::string cardToString(int card) {
    static const char* kSuitLetters = "HDCS"; // Coeur, Carreau, Trèfle, Pique
    int r = rankOf(card);
    std::string rankStr;
    switch (r) {
        case 11: rankStr = "J"; break;
        case 12: rankStr = "Q"; break;
        case 13: rankStr = "K"; break;
        case 14: rankStr = "A"; break;
        default: rankStr = std::to_string(r);
    }
    return rankStr + std::string(1, kSuitLetters[suitOf(card)]);
}

std::string jsonEscape(const std::string& s) {
    std::string out;
    out.reserve(s.size());
    for (char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            default: out += c;
        }
    }
    return out;
}

// ---- Évaluation de main (7 cartes -> meilleure main de 5) ------------------
enum class HandType {
    HighCard, Pair, TwoPair, ThreeOfAKind, Straight,
    Flush, FullHouse, FourOfAKind, StraightFlush
};

struct HandRank {
    HandType type = HandType::HighCard;
    std::vector<int> tiebreak; // du plus significatif au moins significatif
};

std::string handTypeLabel(HandType t) {
    switch (t) {
        case HandType::StraightFlush: return "Quinte Flush";
        case HandType::FourOfAKind: return "Carré";
        case HandType::FullHouse: return "Full";
        case HandType::Flush: return "Couleur";
        case HandType::Straight: return "Suite";
        case HandType::ThreeOfAKind: return "Brelan";
        case HandType::TwoPair: return "Deux Paires";
        case HandType::Pair: return "Paire";
        default: return "Carte Haute";
    }
}

// Cherche la suite la plus haute dans une liste de rangs (avec gestion du "roue" A-2-3-4-5).
std::pair<bool, int> findStraightHigh(std::vector<int> vals) {
    std::sort(vals.rbegin(), vals.rend());
    vals.erase(std::unique(vals.begin(), vals.end()), vals.end());
    if (vals.size() < 5) return {false, 0};

    for (size_t i = 0; i + 4 < vals.size(); ++i) {
        bool ok = true;
        for (int j = 0; j < 4; ++j) {
            if (vals[i + j] - vals[i + j + 1] != 1) { ok = false; break; }
        }
        if (ok) return {true, vals[i]};
    }
    bool hasWheel = std::find(vals.begin(), vals.end(), 14) != vals.end() &&
                    std::find(vals.begin(), vals.end(), 5) != vals.end() &&
                    std::find(vals.begin(), vals.end(), 4) != vals.end() &&
                    std::find(vals.begin(), vals.end(), 3) != vals.end() &&
                    std::find(vals.begin(), vals.end(), 2) != vals.end();
    if (hasWheel) return {true, 5};
    return {false, 0};
}

HandRank evaluateBest(const std::vector<int>& cards) {
    std::vector<int> values;
    std::map<int, std::vector<int>> bySuit;
    for (int c : cards) {
        values.push_back(rankOf(c));
        bySuit[suitOf(c)].push_back(rankOf(c));
    }
    std::sort(values.rbegin(), values.rend());

    bool isFlush = false;
    std::vector<int> flushValues;
    for (auto& [suit, ranks] : bySuit) {
        if ((int)ranks.size() >= 5) {
            isFlush = true;
            flushValues = ranks;
            std::sort(flushValues.rbegin(), flushValues.rend());
            if (flushValues.size() > 5) flushValues.resize(5);
            break;
        }
    }

    auto straightInfo = findStraightHigh(values);
    bool isStraight = straightInfo.first;
    int straightHigh = straightInfo.second;

    bool isStraightFlush = false;
    int straightFlushHigh = 0;
    if (isFlush) {
        std::vector<int> fullFlushRanks;
        for (auto& [suit, ranks] : bySuit) if ((int)ranks.size() >= 5) fullFlushRanks = ranks;
        auto sf = findStraightHigh(fullFlushRanks);
        isStraightFlush = sf.first;
        straightFlushHigh = sf.second;
    }

    std::map<int, int> countByRank;
    for (int v : values) countByRank[v]++;
    std::vector<std::pair<int, int>> counts; // (count, rank)
    for (auto& [r, cnt] : countByRank) counts.emplace_back(cnt, r);
    std::sort(counts.rbegin(), counts.rend());

    if (isStraightFlush) return {HandType::StraightFlush, {straightFlushHigh}};
    if (counts[0].first == 4) return {HandType::FourOfAKind, {counts[0].second, counts[1].second}};
    if (counts[0].first == 3 && counts.size() > 1 && counts[1].first >= 2)
        return {HandType::FullHouse, {counts[0].second, counts[1].second}};
    if (isFlush) return {HandType::Flush, flushValues};
    if (isStraight) return {HandType::Straight, {straightHigh}};
    if (counts[0].first == 3) {
        std::vector<int> kick;
        for (size_t i = 1; i < counts.size(); ++i) kick.push_back(counts[i].second);
        std::sort(kick.rbegin(), kick.rend());
        return {HandType::ThreeOfAKind, {counts[0].second, kick[0], kick[1]}};
    }
    if (counts[0].first == 2 && counts.size() > 1 && counts[1].first == 2) {
        std::vector<int> kick;
        for (size_t i = 2; i < counts.size(); ++i) kick.push_back(counts[i].second);
        std::sort(kick.rbegin(), kick.rend());
        return {HandType::TwoPair, {counts[0].second, counts[1].second, kick.empty() ? 0 : kick[0]}};
    }
    if (counts[0].first == 2) {
        std::vector<int> kick;
        for (size_t i = 1; i < counts.size(); ++i) kick.push_back(counts[i].second);
        std::sort(kick.rbegin(), kick.rend());
        return {HandType::Pair, {counts[0].second, kick[0], kick[1], kick[2]}};
    }
    std::vector<int> top5(values.begin(), values.begin() + std::min((size_t)5, values.size()));
    return {HandType::HighCard, top5};
}

// >0 si a gagne, <0 si b gagne, 0 si égalité
int compareHands(const HandRank& a, const HandRank& b) {
    if (a.type != b.type) return a.type > b.type ? 1 : -1;
    for (size_t i = 0; i < std::min(a.tiebreak.size(), b.tiebreak.size()); ++i) {
        if (a.tiebreak[i] != b.tiebreak[i]) return a.tiebreak[i] > b.tiebreak[i] ? 1 : -1;
    }
    return 0;
}

} // namespace (anonyme)

// =============================================================================
// PokerGame
// =============================================================================

PokerGame::PokerGame() : rng(std::random_device{}()) {}

void PokerGame::resetDeck() {
    deck.clear();
    for (int c = 0; c < 52; ++c) deck.push_back(c);
    deckPos = 0;
}

void PokerGame::shuffleDeck() {
    std::shuffle(deck.begin(), deck.end(), rng);
    deckPos = 0;
}

int PokerGame::drawCard() {
    if (deckPos >= deck.size()) throw std::runtime_error("Plus de cartes dans le paquet");
    return deck[deckPos++];
}

void PokerGame::newGame(int numPlayers, int startingChips, int smallBlindIn) {
    numPlayers = std::clamp(numPlayers, 2, 8);
    startingChips = std::max(startingChips, 1);
    smallBlindIn = std::max(smallBlindIn, 1);

    players.clear();
    for (int i = 0; i < numPlayers; ++i) {
        Player p;
        p.id = i;
        p.name = (i == 0) ? "Vous" : ("Bot " + std::to_string(i));
        p.isHuman = (i == 0);
        p.chips = startingChips;
        players.push_back(p);
    }

    smallBlind = smallBlindIn;
    bigBlind = smallBlindIn * 2;
    dealerIndex = 0;
    currentPlayerIndex = 0;
    handNumber = 0;
    pot = 0;
    currentRoundBet = 0;
    community.clear();
    log.clear();
    phase = Phase::NOT_STARTED;
    lastWinners.clear();
    lastHandTypeLabel.clear();
    lastWasShowdown = false;
    hasLastResult = false;
}

int PokerGame::countEligiblePlayers() const {
    int n = 0;
    for (auto& p : players) if (!p.eliminated) ++n;
    return n;
}

int PokerGame::countNonFolded() const {
    int n = 0;
    for (auto& p : players) if (!p.eliminated && !p.folded) ++n;
    return n;
}

int PokerGame::countActiveBettors() const {
    int n = 0;
    for (auto& p : players) if (!p.eliminated && !p.folded && !p.allIn) ++n;
    return n;
}

int PokerGame::nextSeatIndex(int from, bool skipFolded, bool skipAllIn) const {
    int n = (int)players.size();
    if (n == 0) return from;
    for (int step = 1; step <= n; ++step) {
        int idx = (from + step) % n;
        const Player& p = players[idx];
        if (p.eliminated) continue;
        if (skipFolded && p.folded) continue;
        if (skipAllIn && p.allIn) continue;
        return idx;
    }
    return from;
}

void PokerGame::commitChips(Player& p, int amount) {
    int actual = std::min(amount, p.chips);
    p.chips -= actual;
    p.currentBet += actual;
    pot += actual;
    if (p.chips == 0) p.allIn = true;
}

void PokerGame::dealHoleCards() {
    for (int round = 0; round < 2; ++round) {
        for (auto& p : players) {
            if (p.eliminated) continue;
            p.holeCards.push_back(drawCard());
        }
    }
}

void PokerGame::dealCommunity(int count) {
    for (int i = 0; i < count; ++i) community.push_back(drawCard());
}

void PokerGame::postBlinds() {
    int eligible = countEligiblePlayers();
    int sbIndex, bbIndex;
    if (eligible == 2) {
        // Heads-up : le donneur poste la petite blind.
        sbIndex = dealerIndex;
        bbIndex = nextSeatIndex(dealerIndex, false, false);
    } else {
        sbIndex = nextSeatIndex(dealerIndex, false, false);
        bbIndex = nextSeatIndex(sbIndex, false, false);
    }
    commitChips(players[sbIndex], smallBlind);
    commitChips(players[bbIndex], bigBlind);
    currentRoundBet = std::max(players[sbIndex].currentBet, players[bbIndex].currentBet);
    currentPlayerIndex = nextSeatIndex(bbIndex, true, true);
}

void PokerGame::resetBettingRound() {
    actedThisRound.assign(players.size(), false);
    for (size_t i = 0; i < players.size(); ++i) {
        const Player& p = players[i];
        if (p.eliminated || p.folded || p.allIn) actedThisRound[i] = true;
    }
}

bool PokerGame::isBettingRoundComplete() const {
    if (countActiveBettors() == 0) return true;
    for (size_t i = 0; i < players.size(); ++i) {
        const Player& p = players[i];
        if (p.eliminated || p.folded || p.allIn) continue;
        if (!actedThisRound[i]) return false;
        if (p.currentBet != currentRoundBet) return false;
    }
    return true;
}

void PokerGame::startHand() {
    for (auto& p : players) {
        if (!p.eliminated && p.chips <= 0) p.eliminated = true;
    }
    if (countEligiblePlayers() < 2) {
        phase = Phase::HAND_OVER;
        return;
    }

    for (auto& p : players) {
        if (p.eliminated) continue;
        p.folded = false;
        p.allIn = false;
        p.currentBet = 0;
        p.holeCards.clear();
    }

    ++handNumber;
    if (handNumber > 1) dealerIndex = nextSeatIndex(dealerIndex, false, false);

    resetDeck();
    shuffleDeck();
    community.clear();
    pot = 0;
    currentRoundBet = 0;
    lastWinners.clear();
    lastHandTypeLabel.clear();
    lastWasShowdown = false;
    hasLastResult = false;

    dealHoleCards();
    postBlinds();
    phase = Phase::PREFLOP;
    resetBettingRound();

    log.push_back("Main #" + std::to_string(handNumber) + " — blinds " +
                   std::to_string(smallBlind) + "/" + std::to_string(bigBlind));

    runGameLoop();
}

void PokerGame::awardPotToSinglePlayer(int winnerIndex, const std::string& reason) {
    players[winnerIndex].chips += pot;
    log.push_back(players[winnerIndex].name + " remporte " + std::to_string(pot) + " jetons (" + reason + ")");
    pot = 0;
    lastWinners = {winnerIndex};
    lastHandTypeLabel = reason;
    lastWasShowdown = false;
    hasLastResult = true;
    phase = Phase::HAND_OVER;
}

void PokerGame::resolveShowdown() {
    std::vector<int> contenders;
    for (size_t i = 0; i < players.size(); ++i) {
        if (!players[i].eliminated && !players[i].folded) contenders.push_back((int)i);
    }
    if (contenders.empty()) { phase = Phase::HAND_OVER; return; }
    if (contenders.size() == 1) { awardPotToSinglePlayer(contenders[0], "les autres joueurs se sont couchés"); return; }

    std::vector<HandRank> ranks(players.size());
    HandRank best;
    bool first = true;
    for (int idx : contenders) {
        std::vector<int> full = players[idx].holeCards;
        full.insert(full.end(), community.begin(), community.end());
        ranks[idx] = evaluateBest(full);
        if (first || compareHands(ranks[idx], best) > 0) { best = ranks[idx]; first = false; }
    }

    std::vector<int> winners;
    for (int idx : contenders) {
        if (compareHands(ranks[idx], best) == 0) winners.push_back(idx);
    }

    int share = pot / (int)winners.size();
    int remainder = pot % (int)winners.size();
    for (size_t i = 0; i < winners.size(); ++i) {
        int amount = share + (((int)i < remainder) ? 1 : 0);
        players[winners[i]].chips += amount;
    }

    lastWinners = winners;
    lastHandTypeLabel = handTypeLabel(best.type);
    lastWasShowdown = true;
    hasLastResult = true;

    std::string names;
    for (size_t i = 0; i < winners.size(); ++i) {
        names += players[winners[i]].name;
        if (i + 1 < winners.size()) names += ", ";
    }
    log.push_back(names + " remporte(nt) " + std::to_string(pot) + " jetons avec " + lastHandTypeLabel);

    pot = 0;
    phase = Phase::HAND_OVER;
}

void PokerGame::advanceToNextPhase() {
    for (auto& p : players) p.currentBet = 0;
    currentRoundBet = 0;

    switch (phase) {
        case Phase::PREFLOP: dealCommunity(3); phase = Phase::FLOP; break;
        case Phase::FLOP:     dealCommunity(1); phase = Phase::TURN; break;
        case Phase::TURN:     dealCommunity(1); phase = Phase::RIVER; break;
        case Phase::RIVER:    resolveShowdown(); return;
        default: return;
    }

    resetBettingRound();
    currentPlayerIndex = nextSeatIndex(dealerIndex, true, true);

    // Si tout le monde restant est déjà tapis (ou un seul joueur peut encore
    // miser), on ne peut plus attendre de décision : on enchaîne les streets
    // automatiquement jusqu'au showdown.
    if (countActiveBettors() <= 1 && countNonFolded() > 1) {
        advanceToNextPhase();
    }
}

int PokerGame::evaluateHoleCardStrength(const Player& p) const {
    if (p.holeCards.size() < 2) return 0;
    int r1 = rankOf(p.holeCards[0]);
    int r2 = rankOf(p.holeCards[1]);
    bool suited = suitOf(p.holeCards[0]) == suitOf(p.holeCards[1]);
    bool pair = r1 == r2;

    int score = std::max(r1, r2) * 3 + std::min(r1, r2);
    if (pair) score += 25;
    if (suited) score += 8;
    if (std::abs(r1 - r2) == 1) score += 4; // connecteurs
    return score; // ~ échelle 0 (72 offsuit) à ~70 (paire d'As)
}

void PokerGame::processBotAction(int idx) {
    Player& p = players[idx];
    int toCall = currentRoundBet - p.currentBet;
    int strength = evaluateHoleCardStrength(p);

    ActionType action;
    int raiseAmount = 0;

    if (toCall <= 0) {
        // Peut checker. Relance occasionnelle avec une main forte.
        if (strength > 55 && bigBlind > 0 && (rng() % 100) < 25) {
            action = ActionType::RAISE;
            raiseAmount = currentRoundBet + bigBlind * 2;
        } else {
            action = ActionType::CHECK;
        }
    } else if (strength < 20 && toCall > p.chips / 4 && toCall > bigBlind) {
        action = ActionType::FOLD;
    } else if (toCall >= p.chips) {
        // Suivre revient à faire tapis : seulement avec une main correcte.
        action = (strength > 30) ? ActionType::CALL : ActionType::FOLD;
    } else {
        action = ActionType::CALL;
    }

    playerAction(action, raiseAmount);
}

void PokerGame::runGameLoop() {
    int guard = 0;
    while (phase != Phase::HAND_OVER && guard++ < 200) {
        if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) break;
        Player& p = players[currentPlayerIndex];
        if (p.eliminated || p.folded || p.allIn) {
            currentPlayerIndex = nextSeatIndex(currentPlayerIndex, true, true);
            if (isBettingRoundComplete()) advanceToNextPhase();
            continue;
        }
        if (p.isHuman) break; // on attend l'action du joueur humain
        processBotAction(currentPlayerIndex);
    }
}

void PokerGame::playerAction(ActionType action, int raiseToAmount) {
    if (phase == Phase::HAND_OVER || phase == Phase::NOT_STARTED) return;
    if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) return;

    Player& p = players[currentPlayerIndex];
    if (p.eliminated || p.folded || p.allIn) return;

    switch (action) {
        case ActionType::FOLD:
            p.folded = true;
            log.push_back(p.name + " se couche");
            break;
        case ActionType::CHECK:
            if (p.currentBet < currentRoundBet) {
                // Check invalide (il y a une mise à suivre) -> traité comme call.
                commitChips(p, currentRoundBet - p.currentBet);
                log.push_back(p.name + " suit " + std::to_string(currentRoundBet - p.currentBet));
            } else {
                log.push_back(p.name + " parole");
            }
            break;
        case ActionType::CALL: {
            int amount = currentRoundBet - p.currentBet;
            if (amount > 0) commitChips(p, amount);
            log.push_back(p.name + (p.allIn ? " suit (tapis)" : " suit"));
            break;
        }
        case ActionType::RAISE: {
            int target = std::max(raiseToAmount, currentRoundBet + bigBlind);
            int addAmount = target - p.currentBet;
            if (addAmount <= 0) break;
            commitChips(p, addAmount);
            currentRoundBet = std::max(currentRoundBet, p.currentBet);
            log.push_back(p.name + " relance à " + std::to_string(currentRoundBet) +
                           (p.allIn ? " (tapis)" : ""));
            // Une relance rouvre les parole pour les autres joueurs encore actifs.
            for (size_t i = 0; i < players.size(); ++i) {
                if ((int)i == currentPlayerIndex) continue;
                if (!players[i].eliminated && !players[i].folded && !players[i].allIn) {
                    actedThisRound[i] = false;
                }
            }
            break;
        }
    }

    if (currentPlayerIndex >= 0 && currentPlayerIndex < (int)actedThisRound.size()) {
        actedThisRound[currentPlayerIndex] = true;
    }

    if (countNonFolded() == 1) {
        for (size_t i = 0; i < players.size(); ++i) {
            if (!players[i].eliminated && !players[i].folded) { awardPotToSinglePlayer((int)i, "les autres joueurs se sont couchés"); break; }
        }
        return;
    }

    if (isBettingRoundComplete()) {
        advanceToNextPhase();
    } else {
        currentPlayerIndex = nextSeatIndex(currentPlayerIndex, true, true);
    }

    runGameLoop();
}

bool PokerGame::isHumanTurn() const {
    if (phase == Phase::HAND_OVER || phase == Phase::NOT_STARTED) return false;
    if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) return false;
    const Player& p = players[currentPlayerIndex];
    return p.isHuman && !p.folded && !p.allIn && !p.eliminated;
}

bool PokerGame::isHandOver() const { return phase == Phase::HAND_OVER; }

bool PokerGame::isGameOver() const {
    int withChips = 0;
    for (auto& p : players) if (!p.eliminated && p.chips > 0) ++withChips;
    return withChips <= 1;
}

std::string PokerGame::getStateJson() const {
    std::ostringstream j;

    // toCall / minRaiseTo sont calculés du point de vue du joueur dont c'est
    // le tour (currentPlayerIndex). Valeurs par défaut si aucun tour en cours.
    int toCall = 0;
    int minRaiseTo = currentRoundBet + bigBlind;
    if (currentPlayerIndex >= 0 && currentPlayerIndex < (int)players.size() &&
        phase != Phase::HAND_OVER && phase != Phase::NOT_STARTED) {
        toCall = std::max(0, currentRoundBet - players[currentPlayerIndex].currentBet);
    }

    j << "{";
    j << "\"phase\":\"" << [&] {
        switch (phase) {
            case Phase::NOT_STARTED: return "NOT_STARTED";
            case Phase::PREFLOP: return "PREFLOP";
            case Phase::FLOP: return "FLOP";
            case Phase::TURN: return "TURN";
            case Phase::RIVER: return "RIVER";
            case Phase::HAND_OVER: return "HAND_OVER";
        }
        return "NOT_STARTED";
    }() << "\",";
    j << "\"pot\":" << pot << ",";

    j << "\"communityCards\":[";
    for (size_t i = 0; i < community.size(); ++i) {
        if (i) j << ",";
        j << "\"" << cardToString(community[i]) << "\"";
    }
    j << "],";

    j << "\"players\":[";
    for (size_t i = 0; i < players.size(); ++i) {
        const Player& p = players[i];
        if (i) j << ",";
        bool revealCards = p.isHuman || phase == Phase::HAND_OVER;
        j << "{";
        j << "\"id\":" << p.id << ",";
        j << "\"name\":\"" << jsonEscape(p.name) << "\",";
        j << "\"isHuman\":" << (p.isHuman ? "true" : "false") << ",";
        j << "\"chips\":" << p.chips << ",";
        j << "\"bet\":" << p.currentBet << ",";
        j << "\"folded\":" << (p.folded ? "true" : "false") << ",";
        j << "\"allIn\":" << (p.allIn ? "true" : "false") << ",";
        j << "\"eliminated\":" << (p.eliminated ? "true" : "false") << ",";
        j << "\"holeCards\":[";
        if (revealCards) {
            for (size_t k = 0; k < p.holeCards.size(); ++k) {
                if (k) j << ",";
                j << "\"" << cardToString(p.holeCards[k]) << "\"";
            }
        } else {
            for (size_t k = 0; k < p.holeCards.size(); ++k) {
                if (k) j << ",";
                j << "\"??\"";
            }
        }
        j << "]";
        j << "}";
    }
    j << "],";

    j << "\"currentPlayerIndex\":" << currentPlayerIndex << ",";
    j << "\"toCall\":" << toCall << ",";
    j << "\"minRaiseTo\":" << minRaiseTo << ",";
    j << "\"dealerIndex\":" << dealerIndex << ",";
    j << "\"smallBlind\":" << smallBlind << ",";
    j << "\"bigBlind\":" << bigBlind << ",";
    j << "\"handNumber\":" << handNumber << ",";
    j << "\"isHumanTurn\":" << (isHumanTurn() ? "true" : "false") << ",";
    j << "\"gameOver\":" << (isGameOver() ? "true" : "false") << ",";

    if (hasLastResult) {
        j << "\"handResult\":{";
        j << "\"winners\":[";
        for (size_t i = 0; i < lastWinners.size(); ++i) {
            if (i) j << ",";
            j << lastWinners[i];
        }
        j << "],";
        j << "\"handTypeLabel\":\"" << jsonEscape(lastHandTypeLabel) << "\",";
        j << "\"showdown\":" << (lastWasShowdown ? "true" : "false");
        j << "},";
    } else {
        j << "\"handResult\":null,";
    }

    j << "\"log\":[";
    size_t startIdx = log.size() > 10 ? log.size() - 10 : 0;
    for (size_t i = startIdx; i < log.size(); ++i) {
        if (i > startIdx) j << ",";
        j << "\"" << jsonEscape(log[i]) << "\"";
    }
    j << "]";

    j << "}";
    return j.str();
}

} // namespace poker


// // =============================================================================
// // poker_engine.cpp — Implémentation du moteur de jeu poker::PokerGame
// //
// // Encodage des cartes : entier 0..51
// //   rang  = (carte % 13) + 2   -> 2..14 (14 = As)
// //   couleur = carte / 13        -> 0..3 (Coeur, Carreau, Trèfle, Pique)
// //
// // Limitations connues (choix assumés pour garder le moteur simple et robuste) :
// //   - Pas de side pots : un seul pot commun. En cas de tapis (all-in) à des
// //     montants différents entre plusieurs joueurs, la répartition n'est pas
// //     strictement exacte (cas rare en partie à faible nombre de joueurs, mais
// //     à garder en tête si tu veux un moteur "tournoi" strict plus tard).
// //   - IA des bots volontairement simple : check/call/fold selon la force de
// //     leur main, avec une seule relance possible par bot et par street pour
// //     éviter toute guerre de relances infinie.
// // =============================================================================

// #include "poker_engine.h"

// #include <algorithm>
// #include <map>
// #include <sstream>
// #include <stdexcept>

// namespace poker {

// namespace {

// // ---- Aides carte -----------------------------------------------------------
// inline int rankOf(int card) { return (card % 13) + 2; } // 2..14
// inline int suitOf(int card) { return card / 13; }        // 0..3

// std::string jsonEscape(const std::string& s) {
//     std::string out;
//     out.reserve(s.size());
//     for (char c : s) {
//         switch (c) {
//             case '"': out += "\\\""; break;
//             case '\\': out += "\\\\"; break;
//             case '\n': out += "\\n"; break;
//             default: out += c;
//         }
//     }
//     return out;
// }

// // ---- Évaluation de main (7 cartes -> meilleure main de 5) ------------------
// enum class HandType {
//     HighCard, Pair, TwoPair, ThreeOfAKind, Straight,
//     Flush, FullHouse, FourOfAKind, StraightFlush
// };

// struct HandRank {
//     HandType type = HandType::HighCard;
//     std::vector<int> tiebreak; // du plus significatif au moins significatif
// };

// std::string handTypeLabel(HandType t) {
//     switch (t) {
//         case HandType::StraightFlush: return "Quinte Flush";
//         case HandType::FourOfAKind: return "Carré";
//         case HandType::FullHouse: return "Full";
//         case HandType::Flush: return "Couleur";
//         case HandType::Straight: return "Suite";
//         case HandType::ThreeOfAKind: return "Brelan";
//         case HandType::TwoPair: return "Deux Paires";
//         case HandType::Pair: return "Paire";
//         default: return "Carte Haute";
//     }
// }

// // Cherche la suite la plus haute dans une liste de rangs (avec gestion du "roue" A-2-3-4-5).
// std::pair<bool, int> findStraightHigh(std::vector<int> vals) {
//     std::sort(vals.rbegin(), vals.rend());
//     vals.erase(std::unique(vals.begin(), vals.end()), vals.end());
//     if (vals.size() < 5) return {false, 0};

//     for (size_t i = 0; i + 4 < vals.size(); ++i) {
//         bool ok = true;
//         for (int j = 0; j < 4; ++j) {
//             if (vals[i + j] - vals[i + j + 1] != 1) { ok = false; break; }
//         }
//         if (ok) return {true, vals[i]};
//     }
//     bool hasWheel = std::find(vals.begin(), vals.end(), 14) != vals.end() &&
//                     std::find(vals.begin(), vals.end(), 5) != vals.end() &&
//                     std::find(vals.begin(), vals.end(), 4) != vals.end() &&
//                     std::find(vals.begin(), vals.end(), 3) != vals.end() &&
//                     std::find(vals.begin(), vals.end(), 2) != vals.end();
//     if (hasWheel) return {true, 5};
//     return {false, 0};
// }

// HandRank evaluateBest(const std::vector<int>& cards) {
//     std::vector<int> values;
//     std::map<int, std::vector<int>> bySuit;
//     for (int c : cards) {
//         values.push_back(rankOf(c));
//         bySuit[suitOf(c)].push_back(rankOf(c));
//     }
//     std::sort(values.rbegin(), values.rend());

//     bool isFlush = false;
//     std::vector<int> flushValues;
//     for (auto& [suit, ranks] : bySuit) {
//         if ((int)ranks.size() >= 5) {
//             isFlush = true;
//             flushValues = ranks;
//             std::sort(flushValues.rbegin(), flushValues.rend());
//             if (flushValues.size() > 5) flushValues.resize(5);
//             break;
//         }
//     }

//     auto straightInfo = findStraightHigh(values);
//     bool isStraight = straightInfo.first;
//     int straightHigh = straightInfo.second;

//     bool isStraightFlush = false;
//     int straightFlushHigh = 0;
//     if (isFlush) {
//         std::vector<int> fullFlushRanks;
//         for (auto& [suit, ranks] : bySuit) if ((int)ranks.size() >= 5) fullFlushRanks = ranks;
//         auto sf = findStraightHigh(fullFlushRanks);
//         isStraightFlush = sf.first;
//         straightFlushHigh = sf.second;
//     }

//     std::map<int, int> countByRank;
//     for (int v : values) countByRank[v]++;
//     std::vector<std::pair<int, int>> counts; // (count, rank)
//     for (auto& [r, cnt] : countByRank) counts.emplace_back(cnt, r);
//     std::sort(counts.rbegin(), counts.rend());

//     if (isStraightFlush) return {HandType::StraightFlush, {straightFlushHigh}};
//     if (counts[0].first == 4) return {HandType::FourOfAKind, {counts[0].second, counts[1].second}};
//     if (counts[0].first == 3 && counts.size() > 1 && counts[1].first >= 2)
//         return {HandType::FullHouse, {counts[0].second, counts[1].second}};
//     if (isFlush) return {HandType::Flush, flushValues};
//     if (isStraight) return {HandType::Straight, {straightHigh}};
//     if (counts[0].first == 3) {
//         std::vector<int> kick;
//         for (size_t i = 1; i < counts.size(); ++i) kick.push_back(counts[i].second);
//         std::sort(kick.rbegin(), kick.rend());
//         return {HandType::ThreeOfAKind, {counts[0].second, kick[0], kick[1]}};
//     }
//     if (counts[0].first == 2 && counts.size() > 1 && counts[1].first == 2) {
//         std::vector<int> kick;
//         for (size_t i = 2; i < counts.size(); ++i) kick.push_back(counts[i].second);
//         std::sort(kick.rbegin(), kick.rend());
//         return {HandType::TwoPair, {counts[0].second, counts[1].second, kick.empty() ? 0 : kick[0]}};
//     }
//     if (counts[0].first == 2) {
//         std::vector<int> kick;
//         for (size_t i = 1; i < counts.size(); ++i) kick.push_back(counts[i].second);
//         std::sort(kick.rbegin(), kick.rend());
//         return {HandType::Pair, {counts[0].second, kick[0], kick[1], kick[2]}};
//     }
//     std::vector<int> top5(values.begin(), values.begin() + std::min((size_t)5, values.size()));
//     return {HandType::HighCard, top5};
// }

// // >0 si a gagne, <0 si b gagne, 0 si égalité
// int compareHands(const HandRank& a, const HandRank& b) {
//     if (a.type != b.type) return a.type > b.type ? 1 : -1;
//     for (size_t i = 0; i < std::min(a.tiebreak.size(), b.tiebreak.size()); ++i) {
//         if (a.tiebreak[i] != b.tiebreak[i]) return a.tiebreak[i] > b.tiebreak[i] ? 1 : -1;
//     }
//     return 0;
// }

// } // namespace (anonyme)

// // =============================================================================
// // PokerGame
// // =============================================================================

// PokerGame::PokerGame() : rng(std::random_device{}()) {}

// void PokerGame::resetDeck() {
//     deck.clear();
//     for (int c = 0; c < 52; ++c) deck.push_back(c);
//     deckPos = 0;
// }

// void PokerGame::shuffleDeck() {
//     std::shuffle(deck.begin(), deck.end(), rng);
//     deckPos = 0;
// }

// int PokerGame::drawCard() {
//     if (deckPos >= deck.size()) throw std::runtime_error("Plus de cartes dans le paquet");
//     return deck[deckPos++];
// }

// void PokerGame::newGame(int numPlayers, int startingChips, int smallBlindIn) {
//     numPlayers = std::clamp(numPlayers, 2, 8);
//     startingChips = std::max(startingChips, 1);
//     smallBlindIn = std::max(smallBlindIn, 1);

//     players.clear();
//     for (int i = 0; i < numPlayers; ++i) {
//         Player p;
//         p.id = i;
//         p.name = (i == 0) ? "Vous" : ("Bot " + std::to_string(i));
//         p.isHuman = (i == 0);
//         p.chips = startingChips;
//         players.push_back(p);
//     }

//     smallBlind = smallBlindIn;
//     bigBlind = smallBlindIn * 2;
//     dealerIndex = 0;
//     currentPlayerIndex = 0;
//     handNumber = 0;
//     pot = 0;
//     currentRoundBet = 0;
//     community.clear();
//     log.clear();
//     phase = Phase::NOT_STARTED;
//     lastWinners.clear();
//     lastHandTypeLabel.clear();
//     lastWasShowdown = false;
//     hasLastResult = false;
// }

// int PokerGame::countEligiblePlayers() const {
//     int n = 0;
//     for (auto& p : players) if (!p.eliminated) ++n;
//     return n;
// }

// int PokerGame::countNonFolded() const {
//     int n = 0;
//     for (auto& p : players) if (!p.eliminated && !p.folded) ++n;
//     return n;
// }

// int PokerGame::countActiveBettors() const {
//     int n = 0;
//     for (auto& p : players) if (!p.eliminated && !p.folded && !p.allIn) ++n;
//     return n;
// }

// int PokerGame::nextSeatIndex(int from, bool skipFolded, bool skipAllIn) const {
//     int n = (int)players.size();
//     if (n == 0) return from;
//     for (int step = 1; step <= n; ++step) {
//         int idx = (from + step) % n;
//         const Player& p = players[idx];
//         if (p.eliminated) continue;
//         if (skipFolded && p.folded) continue;
//         if (skipAllIn && p.allIn) continue;
//         return idx;
//     }
//     return from;
// }

// void PokerGame::commitChips(Player& p, int amount) {
//     int actual = std::min(amount, p.chips);
//     p.chips -= actual;
//     p.currentBet += actual;
//     pot += actual;
//     if (p.chips == 0) p.allIn = true;
// }

// void PokerGame::dealHoleCards() {
//     for (int round = 0; round < 2; ++round) {
//         for (auto& p : players) {
//             if (p.eliminated) continue;
//             p.holeCards.push_back(drawCard());
//         }
//     }
// }

// void PokerGame::dealCommunity(int count) {
//     for (int i = 0; i < count; ++i) community.push_back(drawCard());
// }

// void PokerGame::postBlinds() {
//     int eligible = countEligiblePlayers();
//     int sbIndex, bbIndex;
//     if (eligible == 2) {
//         // Heads-up : le donneur poste la petite blind.
//         sbIndex = dealerIndex;
//         bbIndex = nextSeatIndex(dealerIndex, false, false);
//     } else {
//         sbIndex = nextSeatIndex(dealerIndex, false, false);
//         bbIndex = nextSeatIndex(sbIndex, false, false);
//     }
//     commitChips(players[sbIndex], smallBlind);
//     commitChips(players[bbIndex], bigBlind);
//     currentRoundBet = std::max(players[sbIndex].currentBet, players[bbIndex].currentBet);
//     currentPlayerIndex = nextSeatIndex(bbIndex, true, true);
// }

// void PokerGame::resetBettingRound() {
//     actedThisRound.assign(players.size(), false);
//     for (size_t i = 0; i < players.size(); ++i) {
//         const Player& p = players[i];
//         if (p.eliminated || p.folded || p.allIn) actedThisRound[i] = true;
//     }
// }

// bool PokerGame::isBettingRoundComplete() const {
//     if (countActiveBettors() == 0) return true;
//     for (size_t i = 0; i < players.size(); ++i) {
//         const Player& p = players[i];
//         if (p.eliminated || p.folded || p.allIn) continue;
//         if (!actedThisRound[i]) return false;
//         if (p.currentBet != currentRoundBet) return false;
//     }
//     return true;
// }

// void PokerGame::startHand() {
//     for (auto& p : players) {
//         if (!p.eliminated && p.chips <= 0) p.eliminated = true;
//     }
//     if (countEligiblePlayers() < 2) {
//         phase = Phase::HAND_OVER;
//         return;
//     }

//     for (auto& p : players) {
//         if (p.eliminated) continue;
//         p.folded = false;
//         p.allIn = false;
//         p.currentBet = 0;
//         p.holeCards.clear();
//     }

//     ++handNumber;
//     if (handNumber > 1) dealerIndex = nextSeatIndex(dealerIndex, false, false);

//     resetDeck();
//     shuffleDeck();
//     community.clear();
//     pot = 0;
//     currentRoundBet = 0;
//     lastWinners.clear();
//     lastHandTypeLabel.clear();
//     lastWasShowdown = false;
//     hasLastResult = false;

//     dealHoleCards();
//     postBlinds();
//     phase = Phase::PREFLOP;
//     resetBettingRound();

//     log.push_back("Main #" + std::to_string(handNumber) + " — blinds " +
//                    std::to_string(smallBlind) + "/" + std::to_string(bigBlind));

//     runGameLoop();
// }

// void PokerGame::awardPotToSinglePlayer(int winnerIndex, const std::string& reason) {
//     players[winnerIndex].chips += pot;
//     log.push_back(players[winnerIndex].name + " remporte " + std::to_string(pot) + " jetons (" + reason + ")");
//     pot = 0;
//     lastWinners = {winnerIndex};
//     lastHandTypeLabel = reason;
//     lastWasShowdown = false;
//     hasLastResult = true;
//     phase = Phase::HAND_OVER;
// }

// void PokerGame::resolveShowdown() {
//     std::vector<int> contenders;
//     for (size_t i = 0; i < players.size(); ++i) {
//         if (!players[i].eliminated && !players[i].folded) contenders.push_back((int)i);
//     }
//     if (contenders.empty()) { phase = Phase::HAND_OVER; return; }
//     if (contenders.size() == 1) { awardPotToSinglePlayer(contenders[0], "les autres joueurs se sont couchés"); return; }

//     std::vector<HandRank> ranks(players.size());
//     HandRank best;
//     bool first = true;
//     for (int idx : contenders) {
//         std::vector<int> full = players[idx].holeCards;
//         full.insert(full.end(), community.begin(), community.end());
//         ranks[idx] = evaluateBest(full);
//         if (first || compareHands(ranks[idx], best) > 0) { best = ranks[idx]; first = false; }
//     }

//     std::vector<int> winners;
//     for (int idx : contenders) {
//         if (compareHands(ranks[idx], best) == 0) winners.push_back(idx);
//     }

//     int share = pot / (int)winners.size();
//     int remainder = pot % (int)winners.size();
//     for (size_t i = 0; i < winners.size(); ++i) {
//         int amount = share + (((int)i < remainder) ? 1 : 0);
//         players[winners[i]].chips += amount;
//     }

//     lastWinners = winners;
//     lastHandTypeLabel = handTypeLabel(best.type);
//     lastWasShowdown = true;
//     hasLastResult = true;

//     std::string names;
//     for (size_t i = 0; i < winners.size(); ++i) {
//         names += players[winners[i]].name;
//         if (i + 1 < winners.size()) names += ", ";
//     }
//     log.push_back(names + " remporte(nt) " + std::to_string(pot) + " jetons avec " + lastHandTypeLabel);

//     pot = 0;
//     phase = Phase::HAND_OVER;
// }

// void PokerGame::advanceToNextPhase() {
//     for (auto& p : players) p.currentBet = 0;
//     currentRoundBet = 0;

//     switch (phase) {
//         case Phase::PREFLOP: dealCommunity(3); phase = Phase::FLOP; break;
//         case Phase::FLOP:     dealCommunity(1); phase = Phase::TURN; break;
//         case Phase::TURN:     dealCommunity(1); phase = Phase::RIVER; break;
//         case Phase::RIVER:    resolveShowdown(); return;
//         default: return;
//     }

//     resetBettingRound();
//     currentPlayerIndex = nextSeatIndex(dealerIndex, true, true);

//     // Si tout le monde restant est déjà tapis (ou un seul joueur peut encore
//     // miser), on ne peut plus attendre de décision : on enchaîne les streets
//     // automatiquement jusqu'au showdown.
//     if (countActiveBettors() <= 1 && countNonFolded() > 1) {
//         advanceToNextPhase();
//     }
// }

// int PokerGame::evaluateHoleCardStrength(const Player& p) const {
//     if (p.holeCards.size() < 2) return 0;
//     int r1 = rankOf(p.holeCards[0]);
//     int r2 = rankOf(p.holeCards[1]);
//     bool suited = suitOf(p.holeCards[0]) == suitOf(p.holeCards[1]);
//     bool pair = r1 == r2;

//     int score = std::max(r1, r2) * 3 + std::min(r1, r2);
//     if (pair) score += 25;
//     if (suited) score += 8;
//     if (std::abs(r1 - r2) == 1) score += 4; // connecteurs
//     return score; // ~ échelle 0 (72 offsuit) à ~70 (paire d'As)
// }

// void PokerGame::processBotAction(int idx) {
//     Player& p = players[idx];
//     int toCall = currentRoundBet - p.currentBet;
//     int strength = evaluateHoleCardStrength(p);

//     ActionType action;
//     int raiseAmount = 0;

//     if (toCall <= 0) {
//         // Peut checker. Relance occasionnelle avec une main forte.
//         if (strength > 55 && bigBlind > 0 && (rng() % 100) < 25) {
//             action = ActionType::RAISE;
//             raiseAmount = currentRoundBet + bigBlind * 2;
//         } else {
//             action = ActionType::CHECK;
//         }
//     } else if (strength < 20 && toCall > p.chips / 4 && toCall > bigBlind) {
//         action = ActionType::FOLD;
//     } else if (toCall >= p.chips) {
//         // Suivre revient à faire tapis : seulement avec une main correcte.
//         action = (strength > 30) ? ActionType::CALL : ActionType::FOLD;
//     } else {
//         action = ActionType::CALL;
//     }

//     playerAction(action, raiseAmount);
// }

// void PokerGame::runGameLoop() {
//     int guard = 0;
//     while (phase != Phase::HAND_OVER && guard++ < 200) {
//         if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) break;
//         Player& p = players[currentPlayerIndex];
//         if (p.eliminated || p.folded || p.allIn) {
//             currentPlayerIndex = nextSeatIndex(currentPlayerIndex, true, true);
//             if (isBettingRoundComplete()) advanceToNextPhase();
//             continue;
//         }
//         if (p.isHuman) break; // on attend l'action du joueur humain
//         processBotAction(currentPlayerIndex);
//     }
// }

// void PokerGame::playerAction(ActionType action, int raiseToAmount) {
//     if (phase == Phase::HAND_OVER || phase == Phase::NOT_STARTED) return;
//     if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) return;

//     Player& p = players[currentPlayerIndex];
//     if (p.eliminated || p.folded || p.allIn) return;

//     switch (action) {
//         case ActionType::FOLD:
//             p.folded = true;
//             log.push_back(p.name + " se couche");
//             break;
//         case ActionType::CHECK:
//             if (p.currentBet < currentRoundBet) {
//                 // Check invalide (il y a une mise à suivre) -> traité comme call.
//                 commitChips(p, currentRoundBet - p.currentBet);
//                 log.push_back(p.name + " suit " + std::to_string(currentRoundBet - p.currentBet));
//             } else {
//                 log.push_back(p.name + " parole");
//             }
//             break;
//         case ActionType::CALL: {
//             int amount = currentRoundBet - p.currentBet;
//             if (amount > 0) commitChips(p, amount);
//             log.push_back(p.name + (p.allIn ? " suit (tapis)" : " suit"));
//             break;
//         }
//         case ActionType::RAISE: {
//             int target = std::max(raiseToAmount, currentRoundBet + bigBlind);
//             int addAmount = target - p.currentBet;
//             if (addAmount <= 0) break;
//             commitChips(p, addAmount);
//             currentRoundBet = std::max(currentRoundBet, p.currentBet);
//             log.push_back(p.name + " relance à " + std::to_string(currentRoundBet) +
//                            (p.allIn ? " (tapis)" : ""));
//             // Une relance rouvre les parole pour les autres joueurs encore actifs.
//             for (size_t i = 0; i < players.size(); ++i) {
//                 if ((int)i == currentPlayerIndex) continue;
//                 if (!players[i].eliminated && !players[i].folded && !players[i].allIn) {
//                     actedThisRound[i] = false;
//                 }
//             }
//             break;
//         }
//     }

//     if (currentPlayerIndex >= 0 && currentPlayerIndex < (int)actedThisRound.size()) {
//         actedThisRound[currentPlayerIndex] = true;
//     }

//     if (countNonFolded() == 1) {
//         for (size_t i = 0; i < players.size(); ++i) {
//             if (!players[i].eliminated && !players[i].folded) { awardPotToSinglePlayer((int)i, "les autres joueurs se sont couchés"); break; }
//         }
//         return;
//     }

//     if (isBettingRoundComplete()) {
//         advanceToNextPhase();
//     } else {
//         currentPlayerIndex = nextSeatIndex(currentPlayerIndex, true, true);
//     }

//     runGameLoop();
// }

// bool PokerGame::isHumanTurn() const {
//     if (phase == Phase::HAND_OVER || phase == Phase::NOT_STARTED) return false;
//     if (currentPlayerIndex < 0 || currentPlayerIndex >= (int)players.size()) return false;
//     const Player& p = players[currentPlayerIndex];
//     return p.isHuman && !p.folded && !p.allIn && !p.eliminated;
// }

// bool PokerGame::isHandOver() const { return phase == Phase::HAND_OVER; }

// bool PokerGame::isGameOver() const {
//     int withChips = 0;
//     for (auto& p : players) if (!p.eliminated && p.chips > 0) ++withChips;
//     return withChips <= 1;
// }

// std::string PokerGame::getStateJson() const {
//     std::ostringstream j;
//     j << "{";
//     j << "\"handNumber\":" << handNumber << ",";
//     j << "\"phase\":\"" << [&] {
//         switch (phase) {
//             case Phase::NOT_STARTED: return "NOT_STARTED";
//             case Phase::PREFLOP: return "PREFLOP";
//             case Phase::FLOP: return "FLOP";
//             case Phase::TURN: return "TURN";
//             case Phase::RIVER: return "RIVER";
//             case Phase::HAND_OVER: return "HAND_OVER";
//         }
//         return "NOT_STARTED";
//     }() << "\",";
//     j << "\"pot\":" << pot << ",";
//     j << "\"currentRoundBet\":" << currentRoundBet << ",";
//     j << "\"dealerIndex\":" << dealerIndex << ",";
//     j << "\"currentPlayerIndex\":" << currentPlayerIndex << ",";
//     j << "\"isHumanTurn\":" << (isHumanTurn() ? "true" : "false") << ",";
//     j << "\"isHandOver\":" << (isHandOver() ? "true" : "false") << ",";
//     j << "\"isGameOver\":" << (isGameOver() ? "true" : "false") << ",";

//     j << "\"community\":[";
//     for (size_t i = 0; i < community.size(); ++i) {
//         if (i) j << ",";
//         j << community[i];
//     }
//     j << "],";

//     j << "\"players\":[";
//     for (size_t i = 0; i < players.size(); ++i) {
//         const Player& p = players[i];
//         if (i) j << ",";
//         bool revealCards = p.isHuman || phase == Phase::HAND_OVER;
//         j << "{";
//         j << "\"id\":" << p.id << ",";
//         j << "\"name\":\"" << jsonEscape(p.name) << "\",";
//         j << "\"isHuman\":" << (p.isHuman ? "true" : "false") << ",";
//         j << "\"chips\":" << p.chips << ",";
//         j << "\"currentBet\":" << p.currentBet << ",";
//         j << "\"folded\":" << (p.folded ? "true" : "false") << ",";
//         j << "\"allIn\":" << (p.allIn ? "true" : "false") << ",";
//         j << "\"eliminated\":" << (p.eliminated ? "true" : "false") << ",";
//         j << "\"holeCards\":[";
//         if (revealCards) {
//             for (size_t k = 0; k < p.holeCards.size(); ++k) {
//                 if (k) j << ",";
//                 j << p.holeCards[k];
//             }
//         }
//         j << "]";
//         j << "}";
//     }
//     j << "],";

//     j << "\"lastWinners\":[";
//     for (size_t i = 0; i < lastWinners.size(); ++i) {
//         if (i) j << ",";
//         j << lastWinners[i];
//     }
//     j << "],";
//     j << "\"lastHandTypeLabel\":\"" << jsonEscape(lastHandTypeLabel) << "\",";
//     j << "\"lastWasShowdown\":" << (lastWasShowdown ? "true" : "false") << ",";
//     j << "\"hasLastResult\":" << (hasLastResult ? "true" : "false") << ",";

//     j << "\"log\":[";
//     size_t startIdx = log.size() > 10 ? log.size() - 10 : 0;
//     for (size_t i = startIdx; i < log.size(); ++i) {
//         if (i > startIdx) j << ",";
//         j << "\"" << jsonEscape(log[i]) << "\"";
//     }
//     j << "]";

//     j << "}";
//     return j.str();
// }

// } // namespace poker





// // =============================================================================
// // Simulateur de Poker Texas Hold'em (Console) — Version corrigée
// //
// // Corrections apportées par rapport à la version originale :
// //   1. [BUG CRITIQUE] Straight Flush / Royal Flush : la quinte était détectée
// //      sur TOUTES les cartes, indépendamment de la couleur. Une main avec une
// //      couleur (flush) ET une suite (straight) faite de cartes d'AUTRES
// //      couleurs était donc déclarée à tort "Straight Flush".
// //      -> La quinte est maintenant recherchée uniquement parmi les cartes de
// //         la couleur identifiée (flushValues).
// //   2. [BUG] flushValues n'était pas limité aux 5 meilleures cartes, ce qui
// //      pouvait fausser les départages entre deux flush.
// //   3. [BUG] Aucune gestion des égalités : en cas de main strictement
// //      identique entre deux joueurs (split pot), un seul "gagnant" était
// //      désigné arbitrairement. Le pot est maintenant partagé entre tous les
// //      joueurs ex æquo.
// //   4. [MANQUE] Pas de notion de gains : ajout d'un système de jetons, de
// //      mise (ante), de pot et de répartition des gains en fin de manche.
// //   5. [ROBUSTESSE] Validation de la saisie du nombre de joueurs (entrée non
// //      numérique gérée proprement au lieu de laisser cin dans un état
// //      indéterminé).
// //   6. [ROBUSTESSE] Le moteur aléatoire (mt19937) est maintenant initialisé
// //      une seule fois et réutilisé, au lieu d'être recréé à chaque shuffle().
// // =============================================================================

// #include <iostream>
// #include <vector>
// #include <algorithm>
// #include <random>
// #include <string>
// #include <map>
// #include <iomanip>
// #include <limits>

// using namespace std;

// // Enum pour les couleurs
// enum class Suit { Hearts, Diamonds, Clubs, Spades };

// // Enum pour les valeurs (rangs)
// enum class Rank {
//     Two = 2, Three, Four, Five, Six, Seven, Eight, Nine, Ten,
//     Jack, Queen, King, Ace
// };

// // Structure pour une carte
// struct Card {
//     Suit suit;
//     Rank rank;

//     string toString() const {
//         string rankStr;
//         switch (rank) {
//             case Rank::Two: rankStr = "2"; break;
//             case Rank::Three: rankStr = "3"; break;
//             case Rank::Four: rankStr = "4"; break;
//             case Rank::Five: rankStr = "5"; break;
//             case Rank::Six: rankStr = "6"; break;
//             case Rank::Seven: rankStr = "7"; break;
//             case Rank::Eight: rankStr = "8"; break;
//             case Rank::Nine: rankStr = "9"; break;
//             case Rank::Ten: rankStr = "10"; break;
//             case Rank::Jack: rankStr = "J"; break;
//             case Rank::Queen: rankStr = "Q"; break;
//             case Rank::King: rankStr = "K"; break;
//             case Rank::Ace: rankStr = "A"; break;
//         }

//         string suitStr;
//         switch (suit) {
//             case Suit::Hearts: suitStr = "♥"; break;
//             case Suit::Diamonds: suitStr = "♦"; break;
//             case Suit::Clubs: suitStr = "♣"; break;
//             case Suit::Spades: suitStr = "♠"; break;
//         }
//         return rankStr + suitStr;
//     }
// };

// // Classe Deck (paquet de cartes)
// class Deck {
// private:
//     vector<Card> cards;
//     int currentIndex = 0;
//     mt19937 rng; // FIX: moteur aléatoire créé une seule fois, pas à chaque shuffle()

// public:
//     Deck() : rng(random_device{}()) {
//         reset();
//     }

//     void reset() {
//         cards.clear();
//         for (int s = 0; s < 4; ++s) {
//             for (int r = 2; r <= 14; ++r) {  // 2 à 14 (Ace=14)
//                 cards.push_back({static_cast<Suit>(s), static_cast<Rank>(r)});
//             }
//         }
//         currentIndex = 0;
//     }

//     void shuffle() {
//         std::shuffle(cards.begin(), cards.end(), rng);
//         currentIndex = 0;
//     }

//     Card deal() {
//         if (currentIndex >= (int)cards.size()) {
//             throw runtime_error("Plus de cartes dans le paquet !");
//         }
//         return cards[currentIndex++];
//     }

//     int remaining() const {
//         return (int)cards.size() - currentIndex;
//     }
// };

// // Type de main poker (du plus fort au plus faible)
// enum class HandType {
//     HighCard, Pair, TwoPair, ThreeOfAKind, Straight,
//     Flush, FullHouse, FourOfAKind, StraightFlush, RoyalFlush
// };

// // Structure pour représenter une main évaluée
// struct HandRank {
//     HandType type;
//     vector<int> ranks; // Rangs triés pour départager (du plus important au moins important)
// };

// // Recherche d'une suite (5 valeurs consécutives, gère aussi la "petite" suite A-2-3-4-5)
// // Retourne {trouvé, valeur_haute_de_la_suite}
// static pair<bool, int> findStraightHigh(const vector<int>& vals) {
//     vector<int> uniqueVals = vals;
//     sort(uniqueVals.rbegin(), uniqueVals.rend());
//     auto it = unique(uniqueVals.begin(), uniqueVals.end());
//     uniqueVals.resize(distance(uniqueVals.begin(), it));

//     if (uniqueVals.size() < 5) return {false, 0};

//     for (size_t i = 0; i <= uniqueVals.size() - 5; ++i) {
//         bool straight = true;
//         for (int j = 0; j < 4; ++j) {
//             if (uniqueVals[i + j] - uniqueVals[i + j + 1] != 1) {
//                 straight = false;
//                 break;
//             }
//         }
//         if (straight) return {true, uniqueVals[i]};
//     }

//     // Roue (A-5-4-3-2)
//     if (find(uniqueVals.begin(), uniqueVals.end(), 14) != uniqueVals.end() &&
//         find(uniqueVals.begin(), uniqueVals.end(), 5) != uniqueVals.end() &&
//         find(uniqueVals.begin(), uniqueVals.end(), 4) != uniqueVals.end() &&
//         find(uniqueVals.begin(), uniqueVals.end(), 3) != uniqueVals.end() &&
//         find(uniqueVals.begin(), uniqueVals.end(), 2) != uniqueVals.end()) {
//         return {true, 5};
//     }
//     return {false, 0};
// }

// // Fonction pour évaluer la meilleure main de 5 cartes (ou 7 avec community)
// HandRank evaluateHand(const vector<Card>& hand) {
//     if (hand.size() < 5) {
//         return {HandType::HighCard, {}};
//     }

//     // Extraire valeurs et couleurs
//     vector<int> values;
//     map<Suit, int> suitCount;
//     for (const auto& c : hand) {
//         values.push_back(static_cast<int>(c.rank));
//         suitCount[c.suit]++;
//     }
//     sort(values.rbegin(), values.rend()); // Tri descendant

//     // Détecter flush
//     bool isFlush = false;
//     Suit flushSuit = Suit::Hearts;
//     for (auto& [s, cnt] : suitCount) {
//         if (cnt >= 5) {
//             isFlush = true;
//             flushSuit = s;
//             break;
//         }
//     }

//     // Extraire les cartes de la couleur (flush), puis ne garder QUE les 5 meilleures
//     // FIX (#2) : on tronque à 5 cartes pour un départage standard correct.
//     vector<int> flushValues;
//     if (isFlush) {
//         for (const auto& c : hand) {
//             if (c.suit == flushSuit) flushValues.push_back(static_cast<int>(c.rank));
//         }
//         sort(flushValues.rbegin(), flushValues.rend());
//         if (flushValues.size() > 5) flushValues.resize(5);
//     }

//     // Suite générale (toutes couleurs confondues) — utilisée seulement pour un Straight simple
//     auto straightInfo = findStraightHigh(values);
//     bool isStraight = straightInfo.first;
//     int straightHigh = straightInfo.second;

//     // FIX (#1) : Straight Flush / Royal Flush — la suite doit être composée
//     // UNIQUEMENT de cartes de la couleur détectée, pas de n'importe quelle carte.
//     bool isStraightFlush = false;
//     int straightFlushHigh = 0;
//     if (isFlush) {
//         auto sfInfo = findStraightHigh(flushValues); // recherche restreinte à la couleur
//         isStraightFlush = sfInfo.first;
//         straightFlushHigh = sfInfo.second;
//     }

//     // Compter les occurrences de chaque valeur
//     map<int, int> rankCount;
//     for (int v : values) rankCount[v]++;

//     vector<pair<int, int>> countPairs;
//     for (auto& [r, cnt] : rankCount) {
//         countPairs.emplace_back(cnt, r);
//     }
//     sort(countPairs.rbegin(), countPairs.rend()); // Par nombre d'occurrences

//     // Détermination du type de main (du plus fort au plus faible)
//     if (isStraightFlush) {
//         if (straightFlushHigh == 14) return {HandType::RoyalFlush, {14}};
//         return {HandType::StraightFlush, {straightFlushHigh}};
//     }

//     if (countPairs[0].first == 4) {
//         return {HandType::FourOfAKind, {countPairs[0].second, countPairs[1].second}};
//     }

//     if (countPairs[0].first == 3 && countPairs[1].first >= 2) {
//         return {HandType::FullHouse, {countPairs[0].second, countPairs[1].second}};
//     }

//     if (isFlush) {
//         return {HandType::Flush, flushValues};
//     }

//     if (isStraight) {
//         return {HandType::Straight, {straightHigh}};
//     }

//     if (countPairs[0].first == 3) {
//         vector<int> kickers;
//         for (size_t i = 1; i < countPairs.size(); ++i) kickers.push_back(countPairs[i].second);
//         sort(kickers.rbegin(), kickers.rend());
//         return {HandType::ThreeOfAKind, {countPairs[0].second, kickers[0], kickers[1]}};
//     }

//     if (countPairs[0].first == 2 && countPairs[1].first == 2) {
//         vector<int> kickers;
//         for (size_t i = 2; i < countPairs.size(); ++i) kickers.push_back(countPairs[i].second);
//         sort(kickers.rbegin(), kickers.rend());
//         return {HandType::TwoPair, {countPairs[0].second, countPairs[1].second, kickers[0]}};
//     }

//     if (countPairs[0].first == 2) {
//         vector<int> kickers;
//         for (size_t i = 1; i < countPairs.size(); ++i) kickers.push_back(countPairs[i].second);
//         sort(kickers.rbegin(), kickers.rend());
//         return {HandType::Pair, {countPairs[0].second, kickers[0], kickers[1], kickers[2]}};
//     }

//     // High Card
//     vector<int> top5(values.begin(), values.begin() + min((size_t)5, values.size()));
//     return {HandType::HighCard, top5};
// }

// // Comparaison de deux mains : >0 si h1 gagne, <0 si h2 gagne, 0 si égalité parfaite
// int compareHands(const HandRank& h1, const HandRank& h2) {
//     if (h1.type > h2.type) return 1;
//     if (h1.type < h2.type) return -1;

//     // Même type → comparer les kickers
//     for (size_t i = 0; i < min(h1.ranks.size(), h2.ranks.size()); ++i) {
//         if (h1.ranks[i] > h2.ranks[i]) return 1;
//         if (h1.ranks[i] < h2.ranks[i]) return -1;
//     }
//     return 0; // Égalité stricte → split pot
// }

// // Affichage du type de main
// string handTypeToString(HandType type) {
//     switch (type) {
//         case HandType::RoyalFlush: return "Royal Flush";
//         case HandType::StraightFlush: return "Straight Flush";
//         case HandType::FourOfAKind: return "Carré";
//         case HandType::FullHouse: return "Full House";
//         case HandType::Flush: return "Flush";
//         case HandType::Straight: return "Suite";
//         case HandType::ThreeOfAKind: return "Brelan";
//         case HandType::TwoPair: return "Deux Paires";
//         case HandType::Pair: return "Paire";
//         default: return "Haute Carte";
//     }
// }

// int main() {
//     cout << "=== Simulateur de Poker Texas Hold'em (Console) ===\n\n";

//     // FIX (#5) : validation robuste de la saisie
//     int numPlayers = 4;
//     cout << "Nombre de joueurs (2-6) : ";
//     if (!(cin >> numPlayers)) {
//         cin.clear();
//         cin.ignore(numeric_limits<streamsize>::max(), '\n');
//         numPlayers = 4;
//         cout << "Entrée invalide, valeur par défaut utilisée : 4 joueurs.\n";
//     }
//     if (numPlayers < 2 || numPlayers > 6) {
//         cout << "Nombre hors limites, valeur par défaut utilisée : 4 joueurs.\n";
//         numPlayers = 4;
//     }

//     // FIX (#4) : système de jetons / mise / pot (les "gains")
//     const int STARTING_CHIPS = 1000;
//     const int ANTE = 50;
//     vector<int> chips(numPlayers, STARTING_CHIPS);
//     int pot = 0;
//     for (int p = 0; p < numPlayers; ++p) {
//         int bet = min(ANTE, chips[p]); // ne mise pas plus que ce qu'on a
//         chips[p] -= bet;
//         pot += bet;
//     }

//     Deck deck;
//     deck.shuffle();

//     vector<vector<Card>> playerHands(numPlayers);
//     vector<Card> community;

//     // Distribution des hole cards
//     for (int i = 0; i < 2; ++i) {
//         for (int p = 0; p < numPlayers; ++p) {
//             playerHands[p].push_back(deck.deal());
//         }
//     }

//     // Flop
//     deck.deal(); // Burn card
//     for (int i = 0; i < 3; ++i) community.push_back(deck.deal());

//     // Turn
//     deck.deal(); // Burn
//     community.push_back(deck.deal());

//     // River
//     deck.deal(); // Burn
//     community.push_back(deck.deal());

//     // Affichage
//     cout << "\n--- Cartes Communes ---\n";
//     for (const auto& c : community) cout << c.toString() << " ";
//     cout << "\n\n";
//     cout << "Pot (mise de " << ANTE << " jetons par joueur) : " << pot << " jetons\n\n";

//     vector<pair<int, HandRank>> results;

//     for (int p = 0; p < numPlayers; ++p) {
//         vector<Card> fullHand = playerHands[p];
//         fullHand.insert(fullHand.end(), community.begin(), community.end());

//         HandRank rank = evaluateHand(fullHand);
//         results.emplace_back(p, rank);

//         cout << "Joueur " << (p + 1) << " : ";
//         for (const auto& c : playerHands[p]) cout << c.toString() << " ";
//         cout << " → " << handTypeToString(rank.type) << "\n";
//     }

//     // Trier du meilleur au moins bon
//     sort(results.begin(), results.end(), [&](const auto& a, const auto& b) {
//         return compareHands(a.second, b.second) > 0;
//     });

//     // FIX (#3) : gestion des égalités — tous les joueurs dont la main est
//     // strictement égale à la meilleure main partagent le pot (split pot).
//     vector<int> winners;
//     for (const auto& r : results) {
//         if (compareHands(r.second, results[0].second) == 0) {
//             winners.push_back(r.first);
//         } else {
//             break; // results est trié, on peut s'arrêter dès la première main inférieure
//         }
//     }

//     int share = pot / (int)winners.size();
//     int remainder = pot % (int)winners.size();
//     for (size_t i = 0; i < winners.size(); ++i) {
//         chips[winners[i]] += share;
//         if ((int)i < remainder) chips[winners[i]] += 1; // jeton(s) restant(s) aux premiers ex æquo
//     }

//     cout << "\n=== Résultats ===\n";
//     if (winners.size() == 1) {
//         cout << "Gagnant : Joueur " << (winners[0] + 1) << " avec "
//              << handTypeToString(results[0].second.type) << " — remporte " << pot << " jetons !\n";
//     } else {
//         cout << "Égalité (split pot) entre " << winners.size() << " joueurs avec "
//              << handTypeToString(results[0].second.type) << " : ";
//         for (size_t i = 0; i < winners.size(); ++i) {
//             cout << "Joueur " << (winners[i] + 1);
//             if (i + 1 < winners.size()) cout << ", ";
//         }
//         cout << " — chacun remporte " << share << " jetons"
//              << (remainder > 0 ? " (+1 jeton pour les premiers ex æquo)" : "") << "\n";
//     }

//     cout << "\n--- Jetons restants ---\n";
//     for (int p = 0; p < numPlayers; ++p) {
//         cout << "Joueur " << setw(2) << (p + 1) << " : " << setw(5) << chips[p] << " jetons\n";
//     }

//     return 0;
// }
