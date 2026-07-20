import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

// Format code carte (retourné par le C++) :
//   Rang   : 2-9, T(=10), J, Q, K, A
//   Couleur : H=♥  D=♦  C=♣  S=♠
//   Dos    : "??"

const _red   = Color(0xFFCC2200);
const _black = Color(0xFF111827);
const _cardBg = Color(0xFFFAF6EE);
const _hiddenBg = Color(0xFF1D4ED8);

String _suitSymbol(String suit) => switch (suit) {
  'H' => '♥', 'D' => '♦', 'C' => '♣', 'S' => '♠', _ => '?',
};

Color _suitColor(String suit) =>
    (suit == 'H' || suit == 'D') ? _red : _black;

String _rankDisplay(String rank) =>
    rank == 'T' ? '10' : rank;

class PlayingCard extends StatelessWidget {
  final String code;       // ex. "AH", "TD", "??"
  final double width;

  const PlayingCard({super.key, required this.code, this.width = 52});

  @override
  Widget build(BuildContext context) {
    final h = width * 1.42;
    final radius = BorderRadius.circular(6);

    if (code == '??' || code.length < 2) {
      return Container(
        width: width, height: h,
        decoration: BoxDecoration(
          color: _hiddenBg, borderRadius: radius,
          border: Border.all(color: Colors.white24, width: 0.5),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(1,2))],
        ),
        child: Center(
          child: Text('🂠',
            style: TextStyle(fontSize: width * 0.52, color: Colors.white70),
          ),
        ),
      );
    }

    final rank = code[0];
    final suit = code[1];
    final col   = _suitColor(suit);
    final sym   = _suitSymbol(suit);
    final label = _rankDisplay(rank);

    return Container(
      width: width, height: h,
      decoration: BoxDecoration(
        color: _cardBg, borderRadius: radius,
        border: Border.all(color: Colors.black12, width: 0.5),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(1,2))],
      ),
      child: Padding(
        padding: EdgeInsets.all(width * 0.06),
        child: Stack(children: [
          // Coin supérieur gauche
          Align(alignment: Alignment.topLeft, child: _Corner(label, sym, col, width)),
          // Symbole central
          Center(child: Text(sym, style: TextStyle(fontSize: width * 0.42, color: col))),
          // Coin inférieur droit (retourné)
          Align(
            alignment: Alignment.bottomRight,
            child: Transform.rotate(
              angle: 3.14159,
              child: _Corner(label, sym, col, width),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  final String rank, suit;
  final Color color;
  final double cardWidth;

  const _Corner(this.rank, this.suit, this.color, this.cardWidth);

  @override
  Widget build(BuildContext context) {
    final fs = cardWidth * 0.22;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(rank, style: TextStyle(color: color, fontSize: fs, fontWeight: FontWeight.w700, height: 1.1)),
        Text(suit, style: TextStyle(color: color, fontSize: fs * 0.85, height: 1.0)),
      ],
    );
  }
}

/// Carte avec animation de retournement 3D : quand `code` change (ex. dos
/// "??" -> face "AH" au moment du showdown), la carte pivote sur son axe Y
/// et affiche la nouvelle face à mi-parcours — comme si elle était
/// physiquement retournée sur la table.
class AnimatedFlipCard extends StatefulWidget {
  final String code;
  final double width;
  const AnimatedFlipCard({super.key, required this.code, this.width = 52});

  @override
  State<AnimatedFlipCard> createState() => _AnimatedFlipCardState();
}

class _AnimatedFlipCardState extends State<AnimatedFlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late String _oldCode;

  @override
  void initState() {
    super.initState();
    _oldCode = widget.code;
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(AnimatedFlipCard old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) {
      _oldCode = old.code;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // Première moitié : ancienne face qui pivote de 0 à 90°.
        // Seconde moitié : nouvelle face qui pivote de -90° à 0°.
        final showOld = t < 0.5;
        final angle = showOld ? t * math.pi : (t - 1) * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015) // perspective
            ..rotateY(angle),
          child: PlayingCard(code: showOld ? _oldCode : widget.code, width: widget.width),
        );
      },
    );
  }
}

/// Rangée de cartes avec slots vides si nécessaire.
///
/// Quand de nouvelles cartes apparaissent (ex. les 3 du flop en une fois),
/// elles ne se retournent pas toutes en même temps : chacune est révélée
/// l'une après l'autre avec un léger décalage ([staggerDelay]), comme un
/// croupier qui retourne les cartes une à une sur le tapis.
class CardRow extends StatefulWidget {
  final List<String> cards;
  final int totalSlots;
  final double cardWidth;
  final double spacing;
  final Duration staggerDelay;

  const CardRow({
    super.key,
    required this.cards,
    this.totalSlots = 0,
    this.cardWidth = 48,
    this.spacing = 6,
    this.staggerDelay = const Duration(milliseconds: 260),
  });

  @override
  State<CardRow> createState() => _CardRowState();
}

class _CardRowState extends State<CardRow> {
  // Ce qui est réellement affiché à l'écran pour chaque emplacement : soit
  // "??" en attendant son tour d'être révélé, soit la vraie valeur.
  late List<String> _displayed;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    _displayed = List.of(widget.cards);
  }

  @override
  void didUpdateWidget(CardRow old) {
    super.didUpdateWidget(old);
    if (old.cards.length == widget.cards.length) return;

    for (final t in _timers) t.cancel();
    _timers.clear();

    if (widget.cards.length < old.cards.length) {
      // Nouvelle main : la rangée se vide, pas d'animation à orchestrer.
      _displayed = List.of(widget.cards);
      return;
    }

    // De nouvelles cartes sont arrivées : celles déjà affichées ne bougent
    // pas, les nouvelles démarrent cachées puis se révèlent une par une.
    final firstNewIndex = old.cards.length;
    final addedCount = widget.cards.length - old.cards.length;
    _displayed = List.of(_displayed)..addAll(List.filled(addedCount, '??'));

    for (var i = 0; i < addedCount; i++) {
      final slotIndex = firstNewIndex + i;
      _timers.add(Timer(widget.staggerDelay * i, () {
        if (!mounted) return;
        setState(() => _displayed[slotIndex] = widget.cards[slotIndex]);
      }));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slots = widget.totalSlots > widget.cards.length ? widget.totalSlots : widget.cards.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(slots, (i) {
        final hasCard = i < widget.cards.length;
        final code = i < _displayed.length ? _displayed[i] : '??';
        return Padding(
          padding: EdgeInsets.only(left: i > 0 ? widget.spacing : 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: anim,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: hasCard
                ? AnimatedFlipCard(key: ValueKey('card-$i'), code: code, width: widget.cardWidth)
                : _EmptySlot(key: ValueKey('empty-$i'), width: widget.cardWidth),
          ),
        );
      }),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  final double width;
  const _EmptySlot({super.key, required this.width});

  @override
  Widget build(BuildContext context) => Container(
    width: width, height: width * 1.42,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
    ),
  );
}





// import 'dart:math' as math;
// import 'package:flutter/material.dart';

// // Format code carte (retourné par le C++) :
// //   Rang   : 2-9, T(=10), J, Q, K, A
// //   Couleur : H=♥  D=♦  C=♣  S=♠
// //   Dos    : "??"

// const _red   = Color(0xFFCC2200);
// const _black = Color(0xFF111827);
// const _cardBg = Color(0xFFFAF6EE);
// const _hiddenBg = Color(0xFF1D4ED8);

// String _suitSymbol(String suit) => switch (suit) {
//   'H' => '♥', 'D' => '♦', 'C' => '♣', 'S' => '♠', _ => '?',
// };

// Color _suitColor(String suit) =>
//     (suit == 'H' || suit == 'D') ? _red : _black;

// String _rankDisplay(String rank) =>
//     rank == 'T' ? '10' : rank;

// class PlayingCard extends StatelessWidget {
//   final String code;       // ex. "AH", "TD", "??"
//   final double width;

//   const PlayingCard({super.key, required this.code, this.width = 52});

//   @override
//   Widget build(BuildContext context) {
//     final h = width * 1.42;
//     final radius = BorderRadius.circular(6);

//     if (code == '??' || code.length < 2) {
//       return Container(
//         width: width, height: h,
//         decoration: BoxDecoration(
//           color: _hiddenBg, borderRadius: radius,
//           border: Border.all(color: Colors.white24, width: 0.5),
//           boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(1,2))],
//         ),
//         child: Center(
//           child: Text('🂠',
//             style: TextStyle(fontSize: width * 0.52, color: Colors.white70),
//           ),
//         ),
//       );
//     }

//     final rank = code[0];
//     final suit = code[1];
//     final col   = _suitColor(suit);
//     final sym   = _suitSymbol(suit);
//     final label = _rankDisplay(rank);

//     return Container(
//       width: width, height: h,
//       decoration: BoxDecoration(
//         color: _cardBg, borderRadius: radius,
//         border: Border.all(color: Colors.black12, width: 0.5),
//         boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(1,2))],
//       ),
//       child: Padding(
//         padding: EdgeInsets.all(width * 0.06),
//         child: Stack(children: [
//           // Coin supérieur gauche
//           Align(alignment: Alignment.topLeft, child: _Corner(label, sym, col, width)),
//           // Symbole central
//           Center(child: Text(sym, style: TextStyle(fontSize: width * 0.42, color: col))),
//           // Coin inférieur droit (retourné)
//           Align(
//             alignment: Alignment.bottomRight,
//             child: Transform.rotate(
//               angle: 3.14159,
//               child: _Corner(label, sym, col, width),
//             ),
//           ),
//         ]),
//       ),
//     );
//   }
// }

// class _Corner extends StatelessWidget {
//   final String rank, suit;
//   final Color color;
//   final double cardWidth;

//   const _Corner(this.rank, this.suit, this.color, this.cardWidth);

//   @override
//   Widget build(BuildContext context) {
//     final fs = cardWidth * 0.22;
//     return Column(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         Text(rank, style: TextStyle(color: color, fontSize: fs, fontWeight: FontWeight.w700, height: 1.1)),
//         Text(suit, style: TextStyle(color: color, fontSize: fs * 0.85, height: 1.0)),
//       ],
//     );
//   }
// }

// /// Carte avec animation de retournement 3D : quand `code` change (ex. dos
// /// "??" -> face "AH" au moment du showdown), la carte pivote sur son axe Y
// /// et affiche la nouvelle face à mi-parcours — comme si elle était
// /// physiquement retournée sur la table.
// class AnimatedFlipCard extends StatefulWidget {
//   final String code;
//   final double width;
//   const AnimatedFlipCard({super.key, required this.code, this.width = 52});

//   @override
//   State<AnimatedFlipCard> createState() => _AnimatedFlipCardState();
// }

// class _AnimatedFlipCardState extends State<AnimatedFlipCard>
//     with SingleTickerProviderStateMixin {
//   late final AnimationController _controller;
//   late String _oldCode;

//   @override
//   void initState() {
//     super.initState();
//     _oldCode = widget.code;
//     _controller = AnimationController(
//       duration: const Duration(milliseconds: 350),
//       vsync: this,
//     );
//   }

//   @override
//   void didUpdateWidget(AnimatedFlipCard old) {
//     super.didUpdateWidget(old);
//     if (old.code != widget.code) {
//       _oldCode = old.code;
//       _controller.forward(from: 0);
//     }
//   }

//   @override
//   void dispose() {
//     _controller.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return AnimatedBuilder(
//       animation: _controller,
//       builder: (context, _) {
//         final t = _controller.value;
//         // Première moitié : ancienne face qui pivote de 0 à 90°.
//         // Seconde moitié : nouvelle face qui pivote de -90° à 0°.
//         final showOld = t < 0.5;
//         final angle = showOld ? t * math.pi : (t - 1) * math.pi;
//         return Transform(
//           alignment: Alignment.center,
//           transform: Matrix4.identity()
//             ..setEntry(3, 2, 0.0015) // perspective
//             ..rotateY(angle),
//           child: PlayingCard(code: showOld ? _oldCode : widget.code, width: widget.width),
//         );
//       },
//     );
//   }
// }

// /// Rangée de cartes avec slots vides si nécessaire, animée : les nouvelles
// /// cartes apparaissent en fondu/zoom (distribution), et chaque carte se
// /// retourne (via [AnimatedFlipCard]) quand son code change.
// class CardRow extends StatelessWidget {
//   final List<String> cards;
//   final int totalSlots;
//   final double cardWidth;
//   final double spacing;

//   const CardRow({
//     super.key,
//     required this.cards,
//     this.totalSlots = 0,
//     this.cardWidth = 48,
//     this.spacing = 6,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final slots = totalSlots > cards.length ? totalSlots : cards.length;
//     return Row(
//       mainAxisSize: MainAxisSize.min,
//       children: List.generate(slots, (i) {
//         final hasCard = i < cards.length;
//         return Padding(
//           padding: EdgeInsets.only(left: i > 0 ? spacing : 0),
//           child: AnimatedSwitcher(
//             duration: const Duration(milliseconds: 220),
//             transitionBuilder: (child, anim) => ScaleTransition(
//               scale: anim,
//               child: FadeTransition(opacity: anim, child: child),
//             ),
//             child: hasCard
//                 ? AnimatedFlipCard(key: ValueKey('card-$i'), code: cards[i], width: cardWidth)
//                 : _EmptySlot(key: ValueKey('empty-$i'), width: cardWidth),
//           ),
//         );
//       }),
//     );
//   }
// }

// class _EmptySlot extends StatelessWidget {
//   final double width;
//   const _EmptySlot({super.key, required this.width});

//   @override
//   Widget build(BuildContext context) => Container(
//     width: width, height: width * 1.42,
//     decoration: BoxDecoration(
//       borderRadius: BorderRadius.circular(6),
//       border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
//     ),
//   );
// }






// // import 'package:flutter/material.dart';

// // // Format code carte (retourné par le C++) :
// // //   Rang   : 2-9, T(=10), J, Q, K, A
// // //   Couleur : H=♥  D=♦  C=♣  S=♠
// // //   Dos    : "??"

// // const _red   = Color(0xFFCC2200);
// // const _black = Color(0xFF111827);
// // const _cardBg = Color(0xFFFAF6EE);
// // const _hiddenBg = Color(0xFF1D4ED8);

// // String _suitSymbol(String suit) => switch (suit) {
// //   'H' => '♥', 'D' => '♦', 'C' => '♣', 'S' => '♠', _ => '?',
// // };

// // Color _suitColor(String suit) =>
// //     (suit == 'H' || suit == 'D') ? _red : _black;

// // String _rankDisplay(String rank) =>
// //     rank == 'T' ? '10' : rank;

// // class PlayingCard extends StatelessWidget {
// //   final String code;       // ex. "AH", "TD", "??"
// //   final double width;

// //   const PlayingCard({super.key, required this.code, this.width = 52});

// //   @override
// //   Widget build(BuildContext context) {
// //     final h = width * 1.42;
// //     final radius = BorderRadius.circular(6);

// //     if (code == '??' || code.length < 2) {
// //       return Container(
// //         width: width, height: h,
// //         decoration: BoxDecoration(
// //           color: _hiddenBg, borderRadius: radius,
// //           border: Border.all(color: Colors.white24, width: 0.5),
// //           boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(1,2))],
// //         ),
// //         child: Center(
// //           child: Text('🂠',
// //             style: TextStyle(fontSize: width * 0.52, color: Colors.white70),
// //           ),
// //         ),
// //       );
// //     }

// //     final rank = code[0];
// //     final suit = code[1];
// //     final col   = _suitColor(suit);
// //     final sym   = _suitSymbol(suit);
// //     final label = _rankDisplay(rank);

// //     return Container(
// //       width: width, height: h,
// //       decoration: BoxDecoration(
// //         color: _cardBg, borderRadius: radius,
// //         border: Border.all(color: Colors.black12, width: 0.5),
// //         boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(1,2))],
// //       ),
// //       child: Padding(
// //         padding: EdgeInsets.all(width * 0.06),
// //         child: Stack(children: [
// //           // Coin supérieur gauche
// //           Align(alignment: Alignment.topLeft, child: _Corner(label, sym, col, width)),
// //           // Symbole central
// //           Center(child: Text(sym, style: TextStyle(fontSize: width * 0.42, color: col))),
// //           // Coin inférieur droit (retourné)
// //           Align(
// //             alignment: Alignment.bottomRight,
// //             child: Transform.rotate(
// //               angle: 3.14159,
// //               child: _Corner(label, sym, col, width),
// //             ),
// //           ),
// //         ]),
// //       ),
// //     );
// //   }
// // }

// // class _Corner extends StatelessWidget {
// //   final String rank, suit;
// //   final Color color;
// //   final double cardWidth;

// //   const _Corner(this.rank, this.suit, this.color, this.cardWidth);

// //   @override
// //   Widget build(BuildContext context) {
// //     final fs = cardWidth * 0.22;
// //     return Column(
// //       mainAxisSize: MainAxisSize.min,
// //       children: [
// //         Text(rank, style: TextStyle(color: color, fontSize: fs, fontWeight: FontWeight.w700, height: 1.1)),
// //         Text(suit, style: TextStyle(color: color, fontSize: fs * 0.85, height: 1.0)),
// //       ],
// //     );
// //   }
// // }

// // /// Rangée de cartes avec slots vides si nécessaire.
// // class CardRow extends StatelessWidget {
// //   final List<String> cards;
// //   final int totalSlots;
// //   final double cardWidth;
// //   final double spacing;

// //   const CardRow({
// //     super.key,
// //     required this.cards,
// //     this.totalSlots = 0,
// //     this.cardWidth = 48,
// //     this.spacing = 6,
// //   });

// //   @override
// //   Widget build(BuildContext context) {
// //     final slots = totalSlots > cards.length ? totalSlots : cards.length;
// //     return Row(
// //       mainAxisSize: MainAxisSize.min,
// //       children: List.generate(slots, (i) {
// //         return Padding(
// //           padding: EdgeInsets.only(left: i > 0 ? spacing : 0),
// //           child: i < cards.length
// //               ? PlayingCard(code: cards[i], width: cardWidth)
// //               : _EmptySlot(width: cardWidth),
// //         );
// //       }),
// //     );
// //   }
// // }

// // class _EmptySlot extends StatelessWidget {
// //   final double width;
// //   const _EmptySlot({super.key, required this.width});

// //   @override
// //   Widget build(BuildContext context) => Container(
// //     width: width, height: width * 1.42,
// //     decoration: BoxDecoration(
// //       borderRadius: BorderRadius.circular(6),
// //       border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
// //     ),
// //   );
// // }