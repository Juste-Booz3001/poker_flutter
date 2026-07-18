import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/game_provider.dart';

const _gold = Color(0xFFF59E0B);

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  int _players    = kDefaultPlayers;
  int _chips      = kDefaultChips;
  int _smallBlind = kDefaultSmallBlind;

  @override
  Widget build(BuildContext context) {
    final gp = context.watch<GameProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF0B1120),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Titre
                  const Text('♠ Texas Hold\'em ♥',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _gold, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  const Text('Poker C++ · Flutter',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 20),

                  // Stats
                  Row(children: [
                    _StatCard('Victoires', gp.wins.toString(), const Color(0xFF22C55E)),
                    const SizedBox(width: 12),
                    _StatCard('Défaites', gp.losses.toString(), const Color(0xFFEF4444)),
                  ]),
                  const SizedBox(height: 20),

                  const Divider(color: Color(0xFF1E293B)),
                  const SizedBox(height: 16),

                  // Config joueurs
                  _SectionLabel('Joueurs'),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (int n = 2; n <= 6; n++) ...[
                      if (n > 2) const SizedBox(width: 8),
                      _ChoiceChip(n.toString(), _players == n, () => setState(() => _players = n)),
                    ],
                  ]),
                  const SizedBox(height: 16),

                  // Config jetons
                  _SectionLabel('Jetons de départ'),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final c in [500, 1000, 2000, 5000]) ...[
                      if (c != 500) const SizedBox(width: 8),
                      _ChoiceChip(_fmtNum(c), _chips == c, () => setState(() => _chips = c)),
                    ],
                  ]),
                  const SizedBox(height: 16),

                  // Config blinde
                  _SectionLabel('Petite blinde'),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final b in [10, 25, 50, 100]) ...[
                      if (b != 10) const SizedBox(width: 8),
                      _ChoiceChip(b.toString(), _smallBlind == b, () => setState(() => _smallBlind = b)),
                    ],
                  ]),
                  const SizedBox(height: 32),

                  // Bouton lancer
                  ElevatedButton(
                    onPressed: gp.loading ? null : () => gp.newGame(
                      numPlayers: _players, startChips: _chips, smallBlind: _smallBlind),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _gold, foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedCornerShape(12),
                    ),
                    child: gp.loading
                        ? const SizedBox(height: 20, width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Text('Lancer la partie',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _fmtNum(int n) => n >= 1000 ? '${n ~/ 1000}k' : n.toString();
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatCard(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2027),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(color: color, fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
      ]),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
    style: const TextStyle(color: Color(0xFF475569), fontSize: 10, letterSpacing: 1.5));
}

class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ChoiceChip(this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? _gold.withOpacity(0.85) : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? _gold : const Color(0xFF334155),
          width: selected ? 1.5 : 0.5),
      ),
      child: Text(label,
        style: TextStyle(
          color: selected ? Colors.black : Colors.grey,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          fontSize: 13,
        )),
    ),
  );
}

// Alias pour éviter un import Material supplémentaire
class RoundedCornerShape extends RoundedRectangleBorder {
  RoundedCornerShape(double r) : super(borderRadius: BorderRadius.all(Radius.circular(r)));
}
