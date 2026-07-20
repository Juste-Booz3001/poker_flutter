import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import '../lib/poker_ffi_server.dart';
import '../lib/matchmaker.dart';

void main(List<String> args) async {
  final soPath = Platform.environment['POKER_SO_PATH'] ?? './native/build/libpoker_native.so';
  final ffi = PokerFFIServer(soPath);
  final matchmaker = Matchmaker(ffi, tableSize: 4);

  final handler = webSocketHandler((webSocket, _) {
    // Le premier message doit être {"type":"join_queue","name":"..."}
    late final sub;
    sub = webSocket.stream.listen((raw) {
      final msg = jsonDecode(raw as String) as Map<String, dynamic>;
      if (msg['type'] == 'join_queue') {
        matchmaker.enqueue(webSocket, (msg['name'] as String?) ?? 'Joueur');
      }
    });
  });

  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Serveur poker en ligne sur ws://${server.address.host}:${server.port}');
}