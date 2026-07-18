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

/// Rangée de cartes avec slots vides si nécessaire.
class CardRow extends StatelessWidget {
  final List<String> cards;
  final int totalSlots;
  final double cardWidth;
  final double spacing;

  const CardRow({
    super.key,
    required this.cards,
    this.totalSlots = 0,
    this.cardWidth = 48,
    this.spacing = 6,
  });

  @override
  Widget build(BuildContext context) {
    final slots = totalSlots > cards.length ? totalSlots : cards.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(slots, (i) {
        return Padding(
          padding: EdgeInsets.only(left: i > 0 ? spacing : 0),
          child: i < cards.length
              ? PlayingCard(code: cards[i], width: cardWidth)
              : _EmptySlot(width: cardWidth),
        );
      }),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  final double width;
  const _EmptySlot({required this.width});

  @override
  Widget build(BuildContext context) => Container(
    width: width, height: width * 1.42,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
    ),
  );
}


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

// /// Rangée de cartes avec slots vides si nécessaire.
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
//         if (i > 0) final spacer = SizedBox(width: spacing);
//         return Padding(
//           padding: EdgeInsets.only(left: i > 0 ? spacing : 0),
//           child: i < cards.length
//               ? PlayingCard(code: cards[i], width: cardWidth)
//               : _EmptySlot(width: cardWidth),
//         );
//       }),
//     );
//   }
// }

// class _EmptySlot extends StatelessWidget {
//   final double width;
//   const _EmptySlot({required this.width});

//   @override
//   Widget build(BuildContext context) => Container(
//     width: width, height: width * 1.42,
//     decoration: BoxDecoration(
//       borderRadius: BorderRadius.circular(6),
//       // border: Border.all(color: Colors.white18, width: 1),
//       border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
//     ),
//   );
// }
