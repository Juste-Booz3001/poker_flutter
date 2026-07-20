import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class OnlineClient {
  WebSocketChannel? _channel;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messages => _controller.stream;

  void connect(String url) {
    _channel = WebSocketChannel.connect(Uri.parse(url));
    _channel!.stream.listen(
      (raw) => _controller.add(jsonDecode(raw as String) as Map<String, dynamic>),
      onError: (e) => _controller.addError(e),
      onDone: () => _controller.add({'type': 'disconnected'}),
    );
  }

  void joinQueue(String name) =>
      _send({'type': 'join_queue', 'name': name});

  void sendAction(String action, {int amount = 0}) =>
      _send({'type': 'action', 'action': action, 'amount': amount});

  void requestNextHand() => _send({'type': 'next_hand'});

  void _send(Map<String, dynamic> msg) => _channel?.sink.add(jsonEncode(msg));

  void dispose() {
    _channel?.sink.close();
    _controller.close();
  }
}