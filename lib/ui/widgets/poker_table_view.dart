import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../engine/game_state.dart';
import 'playing_card.dart';

const _gold = Color(0xFFF59E0B);

/// Table de poker ovale avec les joueurs disposés tout autour.
///
/// Pas de vrai moteur 3D ici : juste de la trigonométrie (positions sur une
/// ellipse) + des transformations 2D (échelle et opacité selon la position
/// verticale) pour simuler de la profondeur — les sièges "au fond" de la
/// table paraissent plus petits et légèrement estompés par rapport à ceux
/// "au premier plan", comme une vue en perspective.
class PokerTableView extends StatelessWidget {
  final GameState state;
  const PokerTableView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final center = Offset(w / 2, h / 2);
      // Rayon de l'ellipse : on laisse de la marge pour que les sièges
      // (qui ont leur propre taille) ne débordent pas de l'écran.
      final rx = math.max(60.0, w * 0.5 - 78);
      final ry = math.max(50.0, h * 0.5 - 56);

      final players = List<PlayerState>.from(state.players)
        ..sort((a, b) => a.id.compareTo(b.id));
      if (players.isEmpty) return const SizedBox.shrink();
      final human = players.firstWhere((p) => p.isHuman, orElse: () => players.first);
      final bots = players.where((p) => !p.isHuman).toList();

      const gapDeg = 70.0; // arc réservé en bas pour le siège humain
      final seats = <_Seat>[_Seat(human, 90)];

      if (bots.isNotEmpty) {
        final totalArc = 360 - gapDeg;
        final start = 90 + gapDeg / 2;
        for (var i = 0; i < bots.length; i++) {
          final angle = start + totalArc * (i + 1) / (bots.length + 1);
          seats.add(_Seat(bots[i], angle));
        }
      }

      final winners = state.handResult?.winners ?? [];

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: CustomPaint(painter: _TablePainter())),

          // Cartes communes + pot, au centre de la table
          Positioned(
            left: 0, right: 0, top: h / 2 - 42,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CardRow(cards: state.communityCards, totalSlots: 5, cardWidth: 36, spacing: 5),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('POT ${state.pot} 🪙',
                  style: const TextStyle(color: _gold, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              if (state.handResult != null) ...[
                const SizedBox(height: 6),
                _ResultChip(state),
              ],
            ]),
          ),

          // Le(s) siège(s) gagnant(s) sont dessinés en dernier pour passer
          // au premier plan visuel, quelle que soit leur place sur la table.
          for (final seat in seats.where((s) => !winners.contains(s.player.id)))
            _positionedSeat(seat, center, rx, ry, state, winners),
          for (final seat in seats.where((s) => winners.contains(s.player.id)))
            _positionedSeat(seat, center, rx, ry, state, winners),
        ],
      );
    });
  }

  Widget _positionedSeat(_Seat seat, Offset center, double rx, double ry,
      GameState state, List<int> winners) {
    final rad = seat.angleDeg * math.pi / 180;
    final dx = center.dx + rx * math.cos(rad);
    final dy = center.dy + ry * math.sin(rad);
    final isWinner = winners.contains(seat.player.id);

    // Profondeur normalisée : 0 = fond de table, 1 = premier plan.
    // Le gagnant est toujours affiché à sa taille maximale, même s'il est
    // assis au fond de la table, pour qu'on voie bien sa main.
    final t = ((dy - (center.dy - ry)) / (2 * ry)).clamp(0.0, 1.0);
    final scale = isWinner ? 1.15 : 0.70 + 0.35 * t;
    final opacity = isWinner ? 1.0 : 0.80 + 0.20 * t;

    const seatW = 118.0, seatH = 100.0;

    return Positioned(
      left: dx - seatW / 2,
      top: dy - seatH / 2,
      width: seatW,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 400),
        opacity: opacity,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 400),
          curve: isWinner ? Curves.easeOutBack : Curves.easeOut,
          scale: scale,
          child: _TableSeat(
            player: seat.player,
            isCurrentTurn: state.currentPlayerIndex == seat.player.id && state.phase != 'HAND_OVER',
            isDealer: state.dealerIndex == seat.player.id,
            isWinner: isWinner,
          ),
        ),
      ),
    );
  }
}

class _Seat {
  final PlayerState player;
  final double angleDeg;
  _Seat(this.player, this.angleDeg);
}

class _ResultChip extends StatelessWidget {
  final GameState state;
  const _ResultChip(this.state);

  @override
  Widget build(BuildContext context) {
    final result = state.handResult!;
    final winnerPlayers = result.winners
        .map((id) => state.players.firstWhere((p) => p.id == id))
        .toList();
    final names = winnerPlayers.map((p) => p.name).join(', ');
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: _gold.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _gold.withOpacity(0.4)),
        ),
        child: Text('🏆 $names — ${result.handTypeLabel}',
          style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
      ),
      if (result.showdown && winnerPlayers.any((p) => p.holeCards.isNotEmpty)) ...[
        const SizedBox(height: 6),
        Wrap(
          spacing: 10, runSpacing: 4, alignment: WrapAlignment.center,
          children: [
            for (final w in winnerPlayers)
              if (w.holeCards.isNotEmpty)
                CardRow(cards: w.holeCards, cardWidth: 46, spacing: 4),
          ],
        ),
      ],
    ]);
  }
}

/// Tapis ovale : rail en bois + feutre en dégradé radial + liseré doré.
class _TablePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    final railPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF6B4423), Color(0xFF3D2412)],
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
      ).createShader(rect);
    canvas.drawOval(rect, railPaint);

    final feltRect = rect.deflate(size.shortestSide * 0.045);
    final feltPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFF1E7A45), Color(0xFF0B3D1E)],
        radius: 0.9,
      ).createShader(feltRect);
    canvas.drawOval(feltRect, feltPaint);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFF59E0B).withOpacity(0.35);
    canvas.drawOval(feltRect.deflate(6), linePaint);
  }

  @override
  bool shouldRepaint(covariant _TablePainter oldDelegate) => false;
}

/// Siège compact (cartes + nom + jetons + mise), affiché autour de la table.
class _TableSeat extends StatelessWidget {
  final PlayerState player;
  final bool isCurrentTurn;
  final bool isDealer;
  final bool isWinner;

  const _TableSeat({
    required this.player,
    required this.isCurrentTurn,
    required this.isDealer,
    required this.isWinner,
  });

  @override
  Widget build(BuildContext context) {
    final isDimmed = player.eliminated || player.folded;
    final borderColor = isWinner
        ? _gold
        : isCurrentTurn
            ? const Color(0xFF60A5FA)
            : Colors.white24;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isDimmed ? 0.4 : 1.0,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (player.holeCards.isNotEmpty)
          CardRow(cards: player.holeCards, cardWidth: player.isHuman ? 34 : 26, spacing: 3),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF111827).withOpacity(0.92),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: isWinner || isCurrentTurn ? 1.5 : 0.5),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (isDealer) ...[
                Container(
                  width: 14, height: 14,
                  decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const Text('D',
                    style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(player.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              if (isWinner) const Text(' 🏆', style: TextStyle(fontSize: 10)),
            ]),
            const SizedBox(height: 2),
            Text('${player.chips} 🪙',
              style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.w600)),
            if (player.folded)
              const Text('Couché', style: TextStyle(color: Colors.grey, fontSize: 8))
            else if (player.allIn)
              const Text('TAPIS',
                style: TextStyle(color: Color(0xFFEC4899), fontSize: 8, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (player.bet > 0) ...[
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('${player.bet}',
              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600)),
          ),
        ],
      ]),
    );
  }
}




// import 'dart:math' as math;
// import 'package:flutter/material.dart';
// import '../../engine/game_state.dart';
// import 'playing_card.dart';

// const _gold = Color(0xFFF59E0B);

// /// Table de poker ovale avec les joueurs disposés tout autour.
// ///
// /// Pas de vrai moteur 3D ici : juste de la trigonométrie (positions sur une
// /// ellipse) + des transformations 2D (échelle et opacité selon la position
// /// verticale) pour simuler de la profondeur — les sièges "au fond" de la
// /// table paraissent plus petits et légèrement estompés par rapport à ceux
// /// "au premier plan", comme une vue en perspective.
// class PokerTableView extends StatelessWidget {
//   final GameState state;
//   const PokerTableView({super.key, required this.state});

//   @override
//   Widget build(BuildContext context) {
//     return LayoutBuilder(builder: (context, constraints) {
//       final w = constraints.maxWidth;
//       final h = constraints.maxHeight;
//       final center = Offset(w / 2, h / 2);
//       // Rayon de l'ellipse : on laisse de la marge pour que les sièges
//       // (qui ont leur propre taille) ne débordent pas de l'écran.
//       final rx = math.max(60.0, w * 0.5 - 78);
//       final ry = math.max(50.0, h * 0.5 - 56);

//       final players = List<PlayerState>.from(state.players)
//         ..sort((a, b) => a.id.compareTo(b.id));
//       if (players.isEmpty) return const SizedBox.shrink();
//       final human = players.firstWhere((p) => p.isHuman, orElse: () => players.first);
//       final bots = players.where((p) => !p.isHuman).toList();

//       const gapDeg = 70.0; // arc réservé en bas pour le siège humain
//       final seats = <_Seat>[_Seat(human, 90)];

//       if (bots.isNotEmpty) {
//         final totalArc = 360 - gapDeg;
//         final start = 90 + gapDeg / 2;
//         for (var i = 0; i < bots.length; i++) {
//           final angle = start + totalArc * (i + 1) / (bots.length + 1);
//           seats.add(_Seat(bots[i], angle));
//         }
//       }

//       final winners = state.handResult?.winners ?? [];

//       return Stack(
//         clipBehavior: Clip.none,
//         children: [
//           Positioned.fill(child: CustomPaint(painter: _TablePainter())),

//           // Cartes communes + pot, au centre de la table
//           Positioned(
//             left: 0, right: 0, top: h / 2 - 42,
//             child: Column(mainAxisSize: MainAxisSize.min, children: [
//               CardRow(cards: state.communityCards, totalSlots: 5, cardWidth: 36, spacing: 5),
//               const SizedBox(height: 6),
//               Container(
//                 padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
//                 decoration: BoxDecoration(
//                   color: Colors.black.withOpacity(0.35),
//                   borderRadius: BorderRadius.circular(20),
//                 ),
//                 child: Text('POT ${state.pot} 🪙',
//                   style: const TextStyle(color: _gold, fontSize: 12, fontWeight: FontWeight.w700)),
//               ),
//               if (state.handResult != null) ...[
//                 const SizedBox(height: 6),
//                 _ResultChip(state),
//               ],
//             ]),
//           ),

//           for (final seat in seats)
//             _positionedSeat(seat, center, rx, ry, state, winners),
//         ],
//       );
//     });
//   }

//   Widget _positionedSeat(_Seat seat, Offset center, double rx, double ry,
//       GameState state, List<int> winners) {
//     final rad = seat.angleDeg * math.pi / 180;
//     final dx = center.dx + rx * math.cos(rad);
//     final dy = center.dy + ry * math.sin(rad);

//     // Profondeur normalisée : 0 = fond de table, 1 = premier plan.
//     final t = ((dy - (center.dy - ry)) / (2 * ry)).clamp(0.0, 1.0);
//     final scale = 0.70 + 0.35 * t;
//     final opacity = 0.80 + 0.20 * t;

//     const seatW = 118.0, seatH = 100.0;

//     return Positioned(
//       left: dx - seatW / 2,
//       top: dy - seatH / 2,
//       width: seatW,
//       child: Opacity(
//         opacity: opacity,
//         child: Transform.scale(
//           scale: scale,
//           child: _TableSeat(
//             player: seat.player,
//             isCurrentTurn: state.currentPlayerIndex == seat.player.id && state.phase != 'HAND_OVER',
//             isDealer: state.dealerIndex == seat.player.id,
//             isWinner: winners.contains(seat.player.id),
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _Seat {
//   final PlayerState player;
//   final double angleDeg;
//   _Seat(this.player, this.angleDeg);
// }

// class _ResultChip extends StatelessWidget {
//   final GameState state;
//   const _ResultChip(this.state);

//   @override
//   Widget build(BuildContext context) {
//     final result = state.handResult!;
//     final names = result.winners
//         .map((id) => state.players.firstWhere((p) => p.id == id).name)
//         .join(', ');
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
//       decoration: BoxDecoration(
//         color: _gold.withOpacity(0.15),
//         borderRadius: BorderRadius.circular(20),
//         border: Border.all(color: _gold.withOpacity(0.4)),
//       ),
//       child: Text('🏆 $names — ${result.handTypeLabel}',
//         style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
//     );
//   }
// }

// /// Tapis ovale : rail en bois + feutre en dégradé radial + liseré doré.
// class _TablePainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     final rect = Rect.fromLTWH(0, 0, size.width, size.height);

//     final railPaint = Paint()
//       ..shader = const LinearGradient(
//         colors: [Color(0xFF6B4423), Color(0xFF3D2412)],
//         begin: Alignment.topCenter, end: Alignment.bottomCenter,
//       ).createShader(rect);
//     canvas.drawOval(rect, railPaint);

//     final feltRect = rect.deflate(size.shortestSide * 0.045);
//     final feltPaint = Paint()
//       ..shader = const RadialGradient(
//         colors: [Color(0xFF1E7A45), Color(0xFF0B3D1E)],
//         radius: 0.9,
//       ).createShader(feltRect);
//     canvas.drawOval(feltRect, feltPaint);

//     final linePaint = Paint()
//       ..style = PaintingStyle.stroke
//       ..strokeWidth = 1.5
//       ..color = const Color(0xFFF59E0B).withOpacity(0.35);
//     canvas.drawOval(feltRect.deflate(6), linePaint);
//   }

//   @override
//   bool shouldRepaint(covariant _TablePainter oldDelegate) => false;
// }

// /// Siège compact (cartes + nom + jetons + mise), affiché autour de la table.
// class _TableSeat extends StatelessWidget {
//   final PlayerState player;
//   final bool isCurrentTurn;
//   final bool isDealer;
//   final bool isWinner;

//   const _TableSeat({
//     required this.player,
//     required this.isCurrentTurn,
//     required this.isDealer,
//     required this.isWinner,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final isDimmed = player.eliminated || player.folded;
//     final borderColor = isWinner
//         ? _gold
//         : isCurrentTurn
//             ? const Color(0xFF60A5FA)
//             : Colors.white24;

//     return AnimatedOpacity(
//       duration: const Duration(milliseconds: 300),
//       opacity: isDimmed ? 0.4 : 1.0,
//       child: Column(mainAxisSize: MainAxisSize.min, children: [
//         if (player.holeCards.isNotEmpty)
//           CardRow(cards: player.holeCards, cardWidth: player.isHuman ? 34 : 26, spacing: 3),
//         const SizedBox(height: 4),
//         Container(
//           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
//           decoration: BoxDecoration(
//             color: const Color(0xFF111827).withOpacity(0.92),
//             borderRadius: BorderRadius.circular(10),
//             border: Border.all(color: borderColor, width: isWinner || isCurrentTurn ? 1.5 : 0.5),
//           ),
//           child: Column(mainAxisSize: MainAxisSize.min, children: [
//             Row(mainAxisSize: MainAxisSize.min, children: [
//               if (isDealer) ...[
//                 Container(
//                   width: 14, height: 14,
//                   decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
//                   alignment: Alignment.center,
//                   child: const Text('D',
//                     style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.w800)),
//                 ),
//                 const SizedBox(width: 4),
//               ],
//               Flexible(
//                 child: Text(player.name,
//                   overflow: TextOverflow.ellipsis,
//                   style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
//               ),
//               if (isWinner) const Text(' 🏆', style: TextStyle(fontSize: 10)),
//             ]),
//             const SizedBox(height: 2),
//             Text('${player.chips} 🪙',
//               style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.w600)),
//             if (player.folded)
//               const Text('Couché', style: TextStyle(color: Colors.grey, fontSize: 8))
//             else if (player.allIn)
//               const Text('TAPIS',
//                 style: TextStyle(color: Color(0xFFEC4899), fontSize: 8, fontWeight: FontWeight.w700)),
//           ]),
//         ),
//         if (player.bet > 0) ...[
//           const SizedBox(height: 3),
//           Container(
//             padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
//             decoration: BoxDecoration(
//               color: Colors.black.withOpacity(0.4),
//               borderRadius: BorderRadius.circular(10),
//             ),
//             child: Text('${player.bet}',
//               style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600)),
//           ),
//         ],
//       ]),
//     );
//   }
// }