import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/online_game_provider.dart';

const _gold = Color(0xFFF59E0B);
const _serverUrl = 'ws://TON_SERVEUR:8080'; // à adapter une fois hébergé

class OnlineLobbyScreen extends StatelessWidget {
  const OnlineLobbyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final op = context.watch<OnlineGameProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFF0B1120),
      body: Center(
        child: switch (op.status) {
          OnlineStatus.idle => ElevatedButton(
              onPressed: () => op.connectAndQueue(_serverUrl, 'Joueur'),
              style: ElevatedButton.styleFrom(backgroundColor: _gold),
              child: const Text('Trouver une partie')),
          OnlineStatus.connecting || OnlineStatus.queued =>
            const Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(color: _gold),
              SizedBox(height: 12),
              Text('Recherche d\'adversaires...', style: TextStyle(color: Colors.white)),
            ]),
          OnlineStatus.playing =>
            const Text('Partie trouvée !', style: TextStyle(color: Colors.white)),
          OnlineStatus.disconnected =>
            const Text('Connexion perdue', style: TextStyle(color: Colors.red)),
        },
      ),
    );
  }
}