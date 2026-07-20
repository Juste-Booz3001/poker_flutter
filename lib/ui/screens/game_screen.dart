import 'dart:io' show Platform, exit;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:provider/provider.dart';
import '../../engine/game_state.dart';
import '../../providers/game_provider.dart';
import '../widgets/playing_card.dart';
import '../widgets/player_tile.dart';
import '../widgets/poker_table_view.dart';

const _gold       = Color(0xFFF59E0B);
const _tableDark  = Color(0xFF0A1628);
const _feltTop    = Color(0xFF14532D);
const _feltBot    = Color(0xFF052E16);
const _surface    = Color(0xFF111827);

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gp    = context.watch<GameProvider>();
    final state = gp.state;
    if (state == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: _tableDark,
      body: SafeArea(
        child: Stack(children: [
          OrientationBuilder(
            builder: (context, orientation) => orientation == Orientation.landscape
                ? _LandscapeLayout(state, gp)
                : _PortraitLayout(state, gp),
          ),
          if (gp.loading)
            Container(
              color: Colors.black45,
              child: const Center(child: CircularProgressIndicator(color: _gold)),
            ),
        ]),
      ),
    );
  }
}

// ── Disposition portrait (verticale, inchangée) ─────────────────────────────
class _PortraitLayout extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _PortraitLayout(this.state, this.gp);

  @override
  Widget build(BuildContext context) => Column(children: [
    _TopBar(state),
    Expanded(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(children: [
          _BotGrid(state, gp),
          const SizedBox(height: 8),
          _FeltZone(state),
          const SizedBox(height: 8),
          _HumanZone(state, gp),
          const SizedBox(height: 8),
          _ActionLog(state.log),
        ]),
      ),
    ),
  ]);
}

// ── Disposition paysage (table ovale avec sièges disposés en cercle) ───────
class _LandscapeLayout extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _LandscapeLayout(this.state, this.gp);

  @override
  Widget build(BuildContext context) => Column(children: [
    _TopBar(state),
    Expanded(child: PokerTableView(state: state)),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: _ActionPanel(state, gp),
    ),
  ]);
}

// ── Top bar ───────────────────────────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  final GameState state;
  const _TopBar(this.state);

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF060D1A),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _GameMenuButton(),
        Text('Main #${state.handNumber}',
          style: const TextStyle(color: Color(0xFF475569), fontSize: 12)),
        Row(children: [
          Container(width: 7, height: 7,
            decoration: BoxDecoration(color: const Color(0xFF4ADE80), shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(state.phaseLabel,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0F2027),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF1E293B)),
          ),
          child: Text('POT ${state.pot} 🪙',
            style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

// ── Menu partie (quitter / accueil / recommencer) ───────────────────────────
class _GameMenuButton extends StatelessWidget {
  const _GameMenuButton();

  Future<void> _confirmAndRun(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required VoidCallback onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(message, style: const TextStyle(color: Color(0xFF94A3B8))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel, style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirmed == true) onConfirm();
  }

  void _quit() {
    if (Platform.isAndroid || Platform.isIOS) {
      SystemNavigator.pop();
    } else {
      exit(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gp = context.read<GameProvider>();
    return PopupMenuButton<String>(
      icon: const Icon(Icons.menu, color: Colors.white, size: 20),
      color: const Color(0xFF111827),
      onSelected: (value) {
        switch (value) {
          case 'restart':
            _confirmAndRun(context,
              title: 'Recommencer la partie ?',
              message: 'La partie en cours sera perdue et une nouvelle main démarrera avec les mêmes réglages.',
              confirmLabel: 'Recommencer',
              onConfirm: gp.restartGame);
            break;
          case 'home':
            _confirmAndRun(context,
              title: 'Retourner à l\'accueil ?',
              message: 'La partie en cours sera abandonnée.',
              confirmLabel: 'Accueil',
              onConfirm: gp.returnToHome);
            break;
          case 'quit':
            _confirmAndRun(context,
              title: 'Quitter l\'application ?',
              message: 'La partie en cours sera perdue.',
              confirmLabel: 'Quitter',
              onConfirm: _quit);
            break;
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'restart', child: _MenuRow(Icons.refresh, 'Recommencer')),
        PopupMenuItem(value: 'home', child: _MenuRow(Icons.home, 'Accueil')),
        PopupMenuItem(value: 'quit', child: _MenuRow(Icons.exit_to_app, 'Quitter')),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow(this.icon, this.label);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: Colors.white),
      const SizedBox(width: 10),
      Text(label, style: const TextStyle(color: Colors.white)),
    ],
  );
}

// ── Grille bots ───────────────────────────────────────────────────────────────
class _BotGrid extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _BotGrid(this.state, this.gp);

  @override
  Widget build(BuildContext context) {
    final bots = state.players.where((p) => !p.isHuman).toList();
    final winners = state.handResult?.winners ?? [];

    return GridView.builder(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, mainAxisSpacing: 6, crossAxisSpacing: 6,
        childAspectRatio: 1.6,
      ),
      itemCount: bots.length,
      itemBuilder: (_, i) {
        final bot = bots[i];
        return PlayerTile(
          player: bot, compact: true,
          isCurrentTurn: state.currentPlayerIndex == bot.id && state.phase != 'HAND_OVER',
          isDealer: state.dealerIndex == bot.id,
          isWinner: winners.contains(bot.id),
        );
      },
    );
  }
}

// ── Zone felt / cartes communes ───────────────────────────────────────────────
class _FeltZone extends StatelessWidget {
  final GameState state;
  const _FeltZone(this.state);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [_feltTop, _feltBot], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white10),
    ),
    child: Column(children: [
      // 5 emplacements cartes communes
      CardRow(
        cards: state.communityCards,
        totalSlots: 5,
        cardWidth: 50,
        spacing: 7,
      ),
      // Résultat de la main
      if (state.handResult != null) ...[
        const SizedBox(height: 10),
        _ResultBanner(state),
      ],
    ]),
  );
}

class _ResultBanner extends StatelessWidget {
  final GameState state;
  const _ResultBanner(this.state);

  @override
  Widget build(BuildContext context) {
    final result = state.handResult!;
    final winnerPlayers = result.winners
        .map((id) => state.players.firstWhere((p) => p.id == id))
        .toList();
    final winnerNames = winnerPlayers.map((p) => p.name).join(', ');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: _gold.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gold.withOpacity(0.35)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          '🏆 $winnerNames — ${result.handTypeLabel}',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        // Main du/des gagnant(s) affichée en grand, révélée par le flip.
        if (result.showdown && winnerPlayers.any((p) => p.holeCards.isNotEmpty)) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 16, runSpacing: 8, alignment: WrapAlignment.center,
            children: [
              for (final w in winnerPlayers)
                if (w.holeCards.isNotEmpty)
                  CardRow(cards: w.holeCards, cardWidth: 56, spacing: 6),
            ],
          ),
        ],
      ]),
    );
  }
}

// ── Zone joueur humain ────────────────────────────────────────────────────────
class _HumanZone extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _HumanZone(this.state, this.gp);

  @override
  Widget build(BuildContext context) {
    final human   = state.humanPlayer;
    if (human == null) return const SizedBox.shrink();
    final winners = state.handResult?.winners ?? [];

    return Column(children: [
      PlayerTile(
        player: human,
        isCurrentTurn: state.isHumanTurn,
        isDealer: state.dealerIndex == human.id,
        isWinner: winners.contains(human.id),
      ),
      const SizedBox(height: 8),
      _ActionPanel(state, gp),
    ]);
  }
}

// ── Panneau d'actions (partagé entre les dispositions portrait et paysage) ─
class _ActionPanel extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _ActionPanel(this.state, this.gp);

  @override
  Widget build(BuildContext context) {
    final human = state.humanPlayer;

    if (state.gameOver) return _GameOverPanel(state, gp);
    if (state.phase == 'HAND_OVER') return _NextHandBtn(gp);
    if (state.isHumanTurn && human != null) {
      return ActionBar(
        toCall: state.toCall, minRaiseTo: state.minRaiseTo,
        maxChips: human.chips + human.bet, pot: state.pot,
        onFold: gp.fold, onCheck: gp.check, onCall: gp.call,
        onRaise: gp.raise,
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Text('En attente des bots...', style: TextStyle(color: Colors.grey, fontSize: 12)),
    );
  }
}

class _NextHandBtn extends StatelessWidget {
  final GameProvider gp;
  const _NextHandBtn(this.gp);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: ElevatedButton(
      onPressed: gp.loading ? null : gp.startNextHand,
      style: ElevatedButton.styleFrom(
        backgroundColor: _gold, foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: const Text('▶  Manche suivante',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
    ),
  );
}

class _GameOverPanel extends StatelessWidget {
  final GameState state;
  final GameProvider gp;
  const _GameOverPanel(this.state, this.gp);

  @override
  Widget build(BuildContext context) {
    final human = state.humanPlayer;
    final humanWon = human?.eliminated == false &&
        state.players.where((p) => !p.isHuman).every((p) => p.eliminated);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: humanWon ? _gold.withOpacity(0.1) : const Color(0xFFEF4444).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: humanWon ? _gold.withOpacity(0.35) : const Color(0xFFEF4444).withOpacity(0.35)),
        ),
        child: Text(
          humanWon ? '🏆 Vous avez remporté la partie !' : '💀 Partie terminée — vous êtes éliminé',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: humanWon ? _gold : const Color(0xFFEF4444),
            fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 10),
      ElevatedButton(
        onPressed: () => gp.newGame(),
        style: ElevatedButton.styleFrom(
          backgroundColor: _gold, foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: const Text('Nouvelle Partie', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      ),
    ]);
  }
}

// ── Journal des actions ───────────────────────────────────────────────────────
class _ActionLog extends StatelessWidget {
  final List<String> lines;
  const _ActionLog(this.lines);

  @override
  Widget build(BuildContext context) => Container(
    height: 90,
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white10),
    ),
    child: ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: lines.length,
      reverse: true, // dernière action en haut
      itemBuilder: (_, i) => Text(
        '• ${lines[lines.length - 1 - i]}',
        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10, height: 1.7),
      ),
    ),
  );
}








// import 'dart:io' show Platform, exit;
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart' show SystemNavigator;
// import 'package:provider/provider.dart';
// import '../../engine/game_state.dart';
// import '../../providers/game_provider.dart';
// import '../widgets/playing_card.dart';
// import '../widgets/player_tile.dart';
// import '../widgets/poker_table_view.dart';

// const _gold       = Color(0xFFF59E0B);
// const _tableDark  = Color(0xFF0A1628);
// const _feltTop    = Color(0xFF14532D);
// const _feltBot    = Color(0xFF052E16);
// const _surface    = Color(0xFF111827);

// class GameScreen extends StatelessWidget {
//   const GameScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final gp    = context.watch<GameProvider>();
//     final state = gp.state;
//     if (state == null) return const SizedBox.shrink();

//     return Scaffold(
//       backgroundColor: _tableDark,
//       body: SafeArea(
//         child: Stack(children: [
//           OrientationBuilder(
//             builder: (context, orientation) => orientation == Orientation.landscape
//                 ? _LandscapeLayout(state, gp)
//                 : _PortraitLayout(state, gp),
//           ),
//           if (gp.loading)
//             Container(
//               color: Colors.black45,
//               child: const Center(child: CircularProgressIndicator(color: _gold)),
//             ),
//         ]),
//       ),
//     );
//   }
// }

// // ── Disposition portrait (verticale, inchangée) ─────────────────────────────
// class _PortraitLayout extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _PortraitLayout(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) => Column(children: [
//     _TopBar(state),
//     Expanded(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
//         child: Column(children: [
//           _BotGrid(state, gp),
//           const SizedBox(height: 8),
//           _FeltZone(state),
//           const SizedBox(height: 8),
//           _HumanZone(state, gp),
//           const SizedBox(height: 8),
//           _ActionLog(state.log),
//         ]),
//       ),
//     ),
//   ]);
// }

// // ── Disposition paysage (table ovale avec sièges disposés en cercle) ───────
// class _LandscapeLayout extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _LandscapeLayout(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) => Column(children: [
//     _TopBar(state),
//     Expanded(child: PokerTableView(state: state)),
//     Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//       child: _ActionPanel(state, gp),
//     ),
//   ]);
// }

// // ── Top bar ───────────────────────────────────────────────────────────────────
// class _TopBar extends StatelessWidget {
//   final GameState state;
//   const _TopBar(this.state);

//   @override
//   Widget build(BuildContext context) => Container(
//     color: const Color(0xFF060D1A),
//     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//     child: Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: [
//         _GameMenuButton(),
//         Text('Main #${state.handNumber}',
//           style: const TextStyle(color: Color(0xFF475569), fontSize: 12)),
//         Row(children: [
//           Container(width: 7, height: 7,
//             decoration: BoxDecoration(color: const Color(0xFF4ADE80), shape: BoxShape.circle)),
//           const SizedBox(width: 5),
//           Text(state.phaseLabel,
//             style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
//         ]),
//         Container(
//           padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//           decoration: BoxDecoration(
//             color: const Color(0xFF0F2027),
//             borderRadius: BorderRadius.circular(6),
//             border: Border.all(color: const Color(0xFF1E293B)),
//           ),
//           child: Text('POT ${state.pot} 🪙',
//             style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w600)),
//         ),
//       ],
//     ),
//   );
// }

// // ── Menu partie (quitter / accueil / recommencer) ───────────────────────────
// class _GameMenuButton extends StatelessWidget {
//   const _GameMenuButton();

//   Future<void> _confirmAndRun(
//     BuildContext context, {
//     required String title,
//     required String message,
//     required String confirmLabel,
//     required VoidCallback onConfirm,
//   }) async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (ctx) => AlertDialog(
//         backgroundColor: const Color(0xFF111827),
//         title: Text(title, style: const TextStyle(color: Colors.white)),
//         content: Text(message, style: const TextStyle(color: Color(0xFF94A3B8))),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(ctx, false),
//             child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
//           ),
//           TextButton(
//             onPressed: () => Navigator.pop(ctx, true),
//             child: Text(confirmLabel, style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
//           ),
//         ],
//       ),
//     );
//     if (confirmed == true) onConfirm();
//   }

//   void _quit() {
//     if (Platform.isAndroid || Platform.isIOS) {
//       SystemNavigator.pop();
//     } else {
//       exit(0);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final gp = context.read<GameProvider>();
//     return PopupMenuButton<String>(
//       icon: const Icon(Icons.menu, color: Colors.white, size: 20),
//       color: const Color(0xFF111827),
//       onSelected: (value) {
//         switch (value) {
//           case 'restart':
//             _confirmAndRun(context,
//               title: 'Recommencer la partie ?',
//               message: 'La partie en cours sera perdue et une nouvelle main démarrera avec les mêmes réglages.',
//               confirmLabel: 'Recommencer',
//               onConfirm: gp.restartGame);
//             break;
//           case 'home':
//             _confirmAndRun(context,
//               title: 'Retourner à l\'accueil ?',
//               message: 'La partie en cours sera abandonnée.',
//               confirmLabel: 'Accueil',
//               onConfirm: gp.returnToHome);
//             break;
//           case 'quit':
//             _confirmAndRun(context,
//               title: 'Quitter l\'application ?',
//               message: 'La partie en cours sera perdue.',
//               confirmLabel: 'Quitter',
//               onConfirm: _quit);
//             break;
//         }
//       },
//       itemBuilder: (_) => const [
//         PopupMenuItem(value: 'restart', child: _MenuRow(Icons.refresh, 'Recommencer')),
//         PopupMenuItem(value: 'home', child: _MenuRow(Icons.home, 'Accueil')),
//         PopupMenuItem(value: 'quit', child: _MenuRow(Icons.exit_to_app, 'Quitter')),
//       ],
//     );
//   }
// }

// class _MenuRow extends StatelessWidget {
//   final IconData icon;
//   final String label;
//   const _MenuRow(this.icon, this.label);

//   @override
//   Widget build(BuildContext context) => Row(
//     mainAxisSize: MainAxisSize.min,
//     children: [
//       Icon(icon, size: 18, color: Colors.white),
//       const SizedBox(width: 10),
//       Text(label, style: const TextStyle(color: Colors.white)),
//     ],
//   );
// }

// // ── Grille bots ───────────────────────────────────────────────────────────────
// class _BotGrid extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _BotGrid(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) {
//     final bots = state.players.where((p) => !p.isHuman).toList();
//     final winners = state.handResult?.winners ?? [];

//     return GridView.builder(
//       shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
//       gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
//         crossAxisCount: 2, mainAxisSpacing: 6, crossAxisSpacing: 6,
//         childAspectRatio: 1.6,
//       ),
//       itemCount: bots.length,
//       itemBuilder: (_, i) {
//         final bot = bots[i];
//         return PlayerTile(
//           player: bot, compact: true,
//           isCurrentTurn: state.currentPlayerIndex == bot.id && state.phase != 'HAND_OVER',
//           isDealer: state.dealerIndex == bot.id,
//           isWinner: winners.contains(bot.id),
//         );
//       },
//     );
//   }
// }

// // ── Zone felt / cartes communes ───────────────────────────────────────────────
// class _FeltZone extends StatelessWidget {
//   final GameState state;
//   const _FeltZone(this.state);

//   @override
//   Widget build(BuildContext context) => Container(
//     width: double.infinity,
//     padding: const EdgeInsets.all(14),
//     decoration: BoxDecoration(
//       gradient: const LinearGradient(
//         colors: [_feltTop, _feltBot], begin: Alignment.topCenter, end: Alignment.bottomCenter),
//       borderRadius: BorderRadius.circular(16),
//       border: Border.all(color: Colors.white10),
//     ),
//     child: Column(children: [
//       // 5 emplacements cartes communes
//       CardRow(
//         cards: state.communityCards,
//         totalSlots: 5,
//         cardWidth: 50,
//         spacing: 7,
//       ),
//       // Résultat de la main
//       if (state.handResult != null) ...[
//         const SizedBox(height: 10),
//         _ResultBanner(state),
//       ],
//     ]),
//   );
// }

// class _ResultBanner extends StatelessWidget {
//   final GameState state;
//   const _ResultBanner(this.state);

//   @override
//   Widget build(BuildContext context) {
//     final result = state.handResult!;
//     final winnerNames = result.winners
//         .map((id) => state.players.firstWhere((p) => p.id == id).name)
//         .join(', ');

//     return AnimatedContainer(
//       duration: const Duration(milliseconds: 400),
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
//       decoration: BoxDecoration(
//         color: _gold.withOpacity(0.12),
//         borderRadius: BorderRadius.circular(8),
//         border: Border.all(color: _gold.withOpacity(0.35)),
//       ),
//       child: Text(
//         '🏆 $winnerNames — ${result.handTypeLabel}',
//         style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 13),
//         textAlign: TextAlign.center,
//       ),
//     );
//   }
// }

// // ── Zone joueur humain ────────────────────────────────────────────────────────
// class _HumanZone extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _HumanZone(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) {
//     final human   = state.humanPlayer;
//     if (human == null) return const SizedBox.shrink();
//     final winners = state.handResult?.winners ?? [];

//     return Column(children: [
//       PlayerTile(
//         player: human,
//         isCurrentTurn: state.isHumanTurn,
//         isDealer: state.dealerIndex == human.id,
//         isWinner: winners.contains(human.id),
//       ),
//       const SizedBox(height: 8),
//       _ActionPanel(state, gp),
//     ]);
//   }
// }

// // ── Panneau d'actions (partagé entre les dispositions portrait et paysage) ─
// class _ActionPanel extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _ActionPanel(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) {
//     final human = state.humanPlayer;

//     if (state.gameOver) return _GameOverPanel(state, gp);
//     if (state.phase == 'HAND_OVER') return _NextHandBtn(gp);
//     if (state.isHumanTurn && human != null) {
//       return ActionBar(
//         toCall: state.toCall, minRaiseTo: state.minRaiseTo,
//         maxChips: human.chips + human.bet, pot: state.pot,
//         onFold: gp.fold, onCheck: gp.check, onCall: gp.call,
//         onRaise: gp.raise,
//       );
//     }
//     return const Padding(
//       padding: EdgeInsets.symmetric(vertical: 10),
//       child: Text('En attente des bots...', style: TextStyle(color: Colors.grey, fontSize: 12)),
//     );
//   }
// }

// class _NextHandBtn extends StatelessWidget {
//   final GameProvider gp;
//   const _NextHandBtn(this.gp);

//   @override
//   Widget build(BuildContext context) => SizedBox(
//     width: double.infinity,
//     child: ElevatedButton(
//       onPressed: gp.loading ? null : gp.startNextHand,
//       style: ElevatedButton.styleFrom(
//         backgroundColor: _gold, foregroundColor: Colors.black,
//         padding: const EdgeInsets.symmetric(vertical: 14),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       ),
//       child: const Text('▶  Manche suivante',
//         style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
//     ),
//   );
// }

// class _GameOverPanel extends StatelessWidget {
//   final GameState state;
//   final GameProvider gp;
//   const _GameOverPanel(this.state, this.gp);

//   @override
//   Widget build(BuildContext context) {
//     final human = state.humanPlayer;
//     final humanWon = human?.eliminated == false &&
//         state.players.where((p) => !p.isHuman).every((p) => p.eliminated);

//     return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
//       Container(
//         padding: const EdgeInsets.all(14),
//         decoration: BoxDecoration(
//           color: humanWon ? _gold.withOpacity(0.1) : const Color(0xFFEF4444).withOpacity(0.1),
//           borderRadius: BorderRadius.circular(10),
//           border: Border.all(
//             color: humanWon ? _gold.withOpacity(0.35) : const Color(0xFFEF4444).withOpacity(0.35)),
//         ),
//         child: Text(
//           humanWon ? '🏆 Vous avez remporté la partie !' : '💀 Partie terminée — vous êtes éliminé',
//           textAlign: TextAlign.center,
//           style: TextStyle(
//             color: humanWon ? _gold : const Color(0xFFEF4444),
//             fontSize: 14, fontWeight: FontWeight.w700),
//         ),
//       ),
//       const SizedBox(height: 10),
//       ElevatedButton(
//         onPressed: () => gp.newGame(),
//         style: ElevatedButton.styleFrom(
//           backgroundColor: _gold, foregroundColor: Colors.black,
//           padding: const EdgeInsets.symmetric(vertical: 14),
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//         ),
//         child: const Text('Nouvelle Partie', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
//       ),
//     ]);
//   }
// }

// // ── Journal des actions ───────────────────────────────────────────────────────
// class _ActionLog extends StatelessWidget {
//   final List<String> lines;
//   const _ActionLog(this.lines);

//   @override
//   Widget build(BuildContext context) => Container(
//     height: 90,
//     decoration: BoxDecoration(
//       color: _surface,
//       borderRadius: BorderRadius.circular(10),
//       border: Border.all(color: Colors.white10),
//     ),
//     child: ListView.builder(
//       padding: const EdgeInsets.all(8),
//       itemCount: lines.length,
//       reverse: true, // dernière action en haut
//       itemBuilder: (_, i) => Text(
//         '• ${lines[lines.length - 1 - i]}',
//         style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10, height: 1.7),
//       ),
//     ),
//   );
// }