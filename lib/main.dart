import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/game_provider.dart';
import 'ui/screens/lobby_screen.dart';
import 'ui/screens/game_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // L'appli s'adapte au portrait ET au paysage (table ovale en paysage) :
  // on ne verrouille plus l'orientation, on laisse le système gérer la
  // rotation naturellement.
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  // Status bar transparente
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const PokerApp());
}

class PokerApp extends StatelessWidget {
  const PokerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => GameProvider(),
      child: MaterialApp(
        title: "Hold'em Pro",
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        home: const _RootNavigator(),
      ),
    );
  }

  ThemeData _buildTheme() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0B1120),
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFF59E0B),
      onPrimary: Colors.black,
      secondary: Color(0xFF1D4ED8),
      surface: Color(0xFF1E2A3A),
    ),
    fontFamily: 'Roboto',
  );
}

/// Bascule automatiquement entre Lobby et GameScreen selon l'état du Provider.
class _RootNavigator extends StatelessWidget {
  const _RootNavigator();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<GameProvider>().state;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: state == null
          ? const LobbyScreen(key: ValueKey('lobby'))
          : const GameScreen(key: ValueKey('game')),
    );
  }
}








// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:provider/provider.dart';
// import 'providers/game_provider.dart';
// import 'ui/screens/lobby_screen.dart';
// import 'ui/screens/game_screen.dart';

// void main() {
//   WidgetsFlutterBinding.ensureInitialized();
//   // Forcer l'orientation portrait (haut ET bas, pour couvrir le cas où le
//   // téléphone est tenu à l'envers — seul le paysage est exclu).
//   SystemChrome.setPreferredOrientations([
//     DeviceOrientation.portraitUp,
//     DeviceOrientation.portraitDown,
//   ]);
//   // Status bar transparente
//   SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
//     statusBarColor: Colors.transparent,
//     statusBarIconBrightness: Brightness.light,
//   ));
//   runApp(const PokerApp());
// }

// class PokerApp extends StatelessWidget {
//   const PokerApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return ChangeNotifierProvider(
//       create: (_) => GameProvider(),
//       child: MaterialApp(
//         title: "Hold'em Pro",
//         debugShowCheckedModeBanner: false,
//         theme: _buildTheme(),
//         home: const _RootNavigator(),
//       ),
//     );
//   }

//   ThemeData _buildTheme() => ThemeData(
//     useMaterial3: true,
//     brightness: Brightness.dark,
//     scaffoldBackgroundColor: const Color(0xFF0B1120),
//     colorScheme: const ColorScheme.dark(
//       primary: Color(0xFFF59E0B),
//       onPrimary: Colors.black,
//       secondary: Color(0xFF1D4ED8),
//       surface: Color(0xFF1E2A3A),
//     ),
//     fontFamily: 'Roboto',
//   );
// }

// /// Bascule automatiquement entre Lobby et GameScreen selon l'état du Provider.
// class _RootNavigator extends StatelessWidget {
//   const _RootNavigator();

//   @override
//   Widget build(BuildContext context) {
//     final state = context.watch<GameProvider>().state;
//     return AnimatedSwitcher(
//       duration: const Duration(milliseconds: 300),
//       child: state == null
//           ? const LobbyScreen(key: ValueKey('lobby'))
//           : const GameScreen(key: ValueKey('game')),
//     );
//   }
// }

