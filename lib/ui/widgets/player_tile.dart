import 'package:flutter/material.dart';
import '../../engine/game_state.dart';
import 'playing_card.dart';

const _gold    = Color(0xFFF59E0B);
const _surface = Color(0xFF1E2A3A);
const _active  = Color(0xFF1D4ED8);

class PlayerTile extends StatelessWidget {
  final PlayerState player;
  final bool isCurrentTurn;
  final bool isDealer;
  final bool isWinner;
  final bool compact;

  const PlayerTile({
    super.key,
    required this.player,
    this.isCurrentTurn = false,
    this.isDealer = false,
    this.isWinner = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDimmed = player.eliminated || player.folded;
    final borderColor = isWinner
        ? _gold
        : isCurrentTurn
            ? const Color(0xFF60A5FA)
            : Colors.transparent;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isDimmed ? 0.45 : 1.0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: isCurrentTurn ? _active : _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: isWinner || isCurrentTurn ? 1.5 : 0),
          boxShadow: isWinner
              ? [BoxShadow(color: _gold.withOpacity(0.55), blurRadius: 14, spreadRadius: 1)]
              : null,
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ligne 1 : nom + badges
            Row(children: [
              Expanded(
                child: Text(
                  player.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isDealer)    _Badge('D', _gold),
              if (player.allIn) _Badge('ALL-IN', const Color(0xFFEC4899)),
              if (player.folded) _Badge('COUCHÉ', Colors.grey),
              if (player.eliminated) _Badge('ÉLIMINÉ', Colors.grey),
              if (isWinner)    const Text('🏆', style: TextStyle(fontSize: 12)),
            ]),
            const SizedBox(height: 4),
            // Ligne 2 : jetons + mise
            Row(children: [
              const Text('🪙', style: TextStyle(fontSize: 11)),
              const SizedBox(width: 3),
              Text('${player.chips}',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
              if (player.bet > 0) ...[
                const SizedBox(width: 8),
                Text('Mise: ${player.bet}',
                  style: const TextStyle(color: _gold, fontSize: 10)),
              ],
            ]),
            const SizedBox(height: 5),
            // Cartes (l'agrandissement du gagnant est géré ailleurs, dans
            // la bannière de résultat — grossir ici casserait la grille à
            // cellules de taille fixe, comme le bug d'overflow déjà vu).
            if (player.holeCards.isNotEmpty)
              CardRow(
                cards: player.holeCards,
                cardWidth: compact ? 32 : player.isHuman ? 52 : 36,
                spacing: 4,
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 3),
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(
      color: color.withOpacity(0.15),
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: color.withOpacity(0.4), width: 0.5),
    ),
    child: Text(text, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w700)),
  );
}

// =============================================================================
// Barre d'actions humain (Check/Call/Fold + slider de relance)
// =============================================================================

class ActionBar extends StatefulWidget {
  final int toCall;
  final int minRaiseTo;
  final int maxChips;
  final int pot;
  final VoidCallback onFold;
  final VoidCallback onCheck;
  final VoidCallback onCall;
  final ValueChanged<int> onRaise;

  const ActionBar({
    super.key,
    required this.toCall, required this.minRaiseTo,
    required this.maxChips, required this.pot,
    required this.onFold, required this.onCheck,
    required this.onCall,  required this.onRaise,
  });

  @override
  State<ActionBar> createState() => _ActionBarState();
}

class _ActionBarState extends State<ActionBar> {
  late double _raise;

  @override
  void initState() {
    super.initState();
    _raise = widget.minRaiseTo.toDouble();
  }

  @override
  void didUpdateWidget(ActionBar old) {
    super.didUpdateWidget(old);
    if (old.minRaiseTo != widget.minRaiseTo) {
      _raise = widget.minRaiseTo.toDouble();
    }
  }

  bool get _canRaise => widget.maxChips > widget.toCall + widget.minRaiseTo;

  @override
  Widget build(BuildContext context) {
    final canCheck = widget.toCall == 0;

    return Column(children: [
      // Boutons principaux
      Row(children: [
        Expanded(child: _Btn(
          canCheck ? 'CHECK' : 'SUIVRE ${widget.toCall}🪙',
          canCheck ? const Color(0xFF166534) : const Color(0xFF1D4ED8),
          canCheck ? widget.onCheck : widget.onCall,
        )),
        const SizedBox(width: 8),
        Expanded(child: _Btn('SE COUCHER', const Color(0xFF991B1B), widget.onFold)),
      ]),
      // Slider de relance
      if (_canRaise) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Relance', style: TextStyle(color: Colors.grey, fontSize: 11)),
              Text('${_raise.toInt()} 🪙',
                style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 12)),
            ]),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _gold, thumbColor: _gold,
                inactiveTrackColor: Colors.white12, trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              ),
              child: Slider(
                value: _raise.clamp(widget.minRaiseTo.toDouble(), widget.maxChips.toDouble()),
                min: widget.minRaiseTo.toDouble(),
                max: widget.maxChips.toDouble(),
                onChanged: (v) => setState(() => _raise = v),
              ),
            ),
            // Raccourcis
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _ShortcutBtn('Min',    widget.minRaiseTo),
              _ShortcutBtn('½ Pot', (widget.pot / 2).ceil().clamp(widget.minRaiseTo, widget.maxChips)),
              _ShortcutBtn('All-in', widget.maxChips),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: _Btn(
                'RELANCER ${_raise.toInt()} 🪙',
                const Color(0xFFB45309),
                () => widget.onRaise(_raise.toInt()),
              ),
            ),
          ]),
        ),
      ],
    ]);
  }

  Widget _ShortcutBtn(String label, int amount) => TextButton(
    onPressed: () => setState(() => _raise = amount.toDouble()),
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(label, style: const TextStyle(color: _gold, fontSize: 10)),
  );
}

class _Btn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Btn(this.label, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 44,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      alignment: Alignment.center,
      child: Text(label,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
        textAlign: TextAlign.center,
      ),
    ),
  );
}






// import 'package:flutter/material.dart';
// import '../../engine/game_state.dart';
// import 'playing_card.dart';

// const _gold    = Color(0xFFF59E0B);
// const _surface = Color(0xFF1E2A3A);
// const _active  = Color(0xFF1D4ED8);

// class PlayerTile extends StatelessWidget {
//   final PlayerState player;
//   final bool isCurrentTurn;
//   final bool isDealer;
//   final bool isWinner;
//   final bool compact;

//   const PlayerTile({
//     super.key,
//     required this.player,
//     this.isCurrentTurn = false,
//     this.isDealer = false,
//     this.isWinner = false,
//     this.compact = false,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final isDimmed = player.eliminated || player.folded;
//     final borderColor = isWinner
//         ? _gold
//         : isCurrentTurn
//             ? const Color(0xFF60A5FA)
//             : Colors.transparent;

//     return AnimatedOpacity(
//       duration: const Duration(milliseconds: 300),
//       opacity: isDimmed ? 0.45 : 1.0,
//       child: AnimatedContainer(
//         duration: const Duration(milliseconds: 250),
//         decoration: BoxDecoration(
//           color: isCurrentTurn ? _active : _surface,
//           borderRadius: BorderRadius.circular(10),
//           border: Border.all(color: borderColor, width: isWinner || isCurrentTurn ? 1.5 : 0),
//         ),
//         padding: const EdgeInsets.all(8),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             // Ligne 1 : nom + badges
//             Row(children: [
//               Expanded(
//                 child: Text(
//                   player.name,
//                   style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
//                   overflow: TextOverflow.ellipsis,
//                 ),
//               ),
//               if (isDealer)    _Badge('D', _gold),
//               if (player.allIn) _Badge('ALL-IN', const Color(0xFFEC4899)),
//               if (player.folded) _Badge('COUCHÉ', Colors.grey),
//               if (player.eliminated) _Badge('ÉLIMINÉ', Colors.grey),
//               if (isWinner)    const Text('🏆', style: TextStyle(fontSize: 12)),
//             ]),
//             const SizedBox(height: 4),
//             // Ligne 2 : jetons + mise
//             Row(children: [
//               const Text('🪙', style: TextStyle(fontSize: 11)),
//               const SizedBox(width: 3),
//               Text('${player.chips}',
//                 style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
//               if (player.bet > 0) ...[
//                 const SizedBox(width: 8),
//                 Text('Mise: ${player.bet}',
//                   style: const TextStyle(color: _gold, fontSize: 10)),
//               ],
//             ]),
//             const SizedBox(height: 5),
//             // Cartes
//             if (player.holeCards.isNotEmpty)
//               CardRow(
//                 cards: player.holeCards,
//                 cardWidth: compact ? 32 : player.isHuman ? 52 : 36,
//                 spacing: 4,
//               ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _Badge extends StatelessWidget {
//   final String text;
//   final Color color;
//   const _Badge(this.text, this.color);

//   @override
//   Widget build(BuildContext context) => Container(
//     margin: const EdgeInsets.only(left: 3),
//     padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
//     decoration: BoxDecoration(
//       color: color.withOpacity(0.15),
//       borderRadius: BorderRadius.circular(3),
//       border: Border.all(color: color.withOpacity(0.4), width: 0.5),
//     ),
//     child: Text(text, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w700)),
//   );
// }

// // =============================================================================
// // Barre d'actions humain (Check/Call/Fold + slider de relance)
// // =============================================================================

// class ActionBar extends StatefulWidget {
//   final int toCall;
//   final int minRaiseTo;
//   final int maxChips;
//   final int pot;
//   final VoidCallback onFold;
//   final VoidCallback onCheck;
//   final VoidCallback onCall;
//   final ValueChanged<int> onRaise;

//   const ActionBar({
//     super.key,
//     required this.toCall, required this.minRaiseTo,
//     required this.maxChips, required this.pot,
//     required this.onFold, required this.onCheck,
//     required this.onCall,  required this.onRaise,
//   });

//   @override
//   State<ActionBar> createState() => _ActionBarState();
// }

// class _ActionBarState extends State<ActionBar> {
//   late double _raise;

//   @override
//   void initState() {
//     super.initState();
//     _raise = widget.minRaiseTo.toDouble();
//   }

//   @override
//   void didUpdateWidget(ActionBar old) {
//     super.didUpdateWidget(old);
//     if (old.minRaiseTo != widget.minRaiseTo) {
//       _raise = widget.minRaiseTo.toDouble();
//     }
//   }

//   bool get _canRaise => widget.maxChips > widget.toCall + widget.minRaiseTo;

//   @override
//   Widget build(BuildContext context) {
//     final canCheck = widget.toCall == 0;

//     return Column(children: [
//       // Boutons principaux
//       Row(children: [
//         Expanded(child: _Btn(
//           canCheck ? 'CHECK' : 'SUIVRE ${widget.toCall}🪙',
//           canCheck ? const Color(0xFF166534) : const Color(0xFF1D4ED8),
//           canCheck ? widget.onCheck : widget.onCall,
//         )),
//         const SizedBox(width: 8),
//         Expanded(child: _Btn('SE COUCHER', const Color(0xFF991B1B), widget.onFold)),
//       ]),
//       // Slider de relance
//       if (_canRaise) ...[
//         const SizedBox(height: 8),
//         Container(
//           padding: const EdgeInsets.all(10),
//           decoration: BoxDecoration(
//             color: const Color(0xFF111827),
//             borderRadius: BorderRadius.circular(10),
//             border: Border.all(color: Colors.white12),
//           ),
//           child: Column(children: [
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
//               const Text('Relance', style: TextStyle(color: Colors.grey, fontSize: 11)),
//               Text('${_raise.toInt()} 🪙',
//                 style: const TextStyle(color: _gold, fontWeight: FontWeight.w600, fontSize: 12)),
//             ]),
//             SliderTheme(
//               data: SliderTheme.of(context).copyWith(
//                 activeTrackColor: _gold, thumbColor: _gold,
//                 inactiveTrackColor: Colors.white12, trackHeight: 3,
//                 thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
//               ),
//               child: Slider(
//                 value: _raise.clamp(widget.minRaiseTo.toDouble(), widget.maxChips.toDouble()),
//                 min: widget.minRaiseTo.toDouble(),
//                 max: widget.maxChips.toDouble(),
//                 onChanged: (v) => setState(() => _raise = v),
//               ),
//             ),
//             // Raccourcis
//             Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
//               _ShortcutBtn('Min',    widget.minRaiseTo),
//               _ShortcutBtn('½ Pot', (widget.pot / 2).ceil().clamp(widget.minRaiseTo, widget.maxChips)),
//               _ShortcutBtn('All-in', widget.maxChips),
//             ]),
//             const SizedBox(height: 8),
//             SizedBox(
//               width: double.infinity,
//               child: _Btn(
//                 'RELANCER ${_raise.toInt()} 🪙',
//                 const Color(0xFFB45309),
//                 () => widget.onRaise(_raise.toInt()),
//               ),
//             ),
//           ]),
//         ),
//       ],
//     ]);
//   }

//   Widget _ShortcutBtn(String label, int amount) => TextButton(
//     onPressed: () => setState(() => _raise = amount.toDouble()),
//     style: TextButton.styleFrom(
//       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
//       minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap,
//     ),
//     child: Text(label, style: const TextStyle(color: _gold, fontSize: 10)),
//   );
// }

// class _Btn extends StatelessWidget {
//   final String label;
//   final Color color;
//   final VoidCallback onTap;
//   const _Btn(this.label, this.color, this.onTap);

//   @override
//   Widget build(BuildContext context) => GestureDetector(
//     onTap: onTap,
//     child: Container(
//       height: 44,
//       decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
//       alignment: Alignment.center,
//       child: Text(label,
//         style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
//         textAlign: TextAlign.center,
//       ),
//     ),
//   );
// }
