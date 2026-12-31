import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/api_config.dart';

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  String? _currentUserId;

  final _messageCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _seenCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _typingCtrl = StreamController<String>.broadcast();
  final _stopTypingCtrl = StreamController<String>.broadcast();
  final _statusCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _deletedCtrl = StreamController<String>.broadcast();
  final _editedCtrl = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onMessage => _messageCtrl.stream;
  Stream<Map<String, dynamic>> get onSeenUpdate => _seenCtrl.stream;
  Stream<String> get onTyping => _typingCtrl.stream;
  Stream<String> get onStopTyping => _stopTypingCtrl.stream;
  Stream<Map<String, dynamic>> get onStatusChange => _statusCtrl.stream;
  Stream<String> get onMessageDeleted => _deletedCtrl.stream;
  Stream<Map<String, dynamic>> get onMessageEdited => _editedCtrl.stream;

  bool get isConnected => _socket?.connected ?? false;

  void connect({required String token, required String userId}) {
    if (_socket != null && _currentUserId == userId && _socket!.connected) {
      return;
    }
    disconnect();
    _currentUserId = userId;

    final socket = io.io(
      ApiConfig.baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .build(),
    );

    socket.onConnect((_) {
      socket.emit('setup', userId);
    });

    socket.on('receive_message', (data) {
      if (data is Map) _messageCtrl.add(Map<String, dynamic>.from(data));
    });

    socket.on('messages_seen_update', (data) {
      if (data is Map) _seenCtrl.add(Map<String, dynamic>.from(data));
    });

    socket.on('typing', (data) {
      if (data is Map && data['sender'] != null) {
        _typingCtrl.add(data['sender'].toString());
      }
    });

    socket.on('stop_typing', (data) {
      if (data is Map && data['sender'] != null) {
        _stopTypingCtrl.add(data['sender'].toString());
      }
    });

    socket.on('user_status_change', (data) {
      if (data is Map) _statusCtrl.add(Map<String, dynamic>.from(data));
    });

    socket.on('message_deleted', (data) {
      if (data is Map && data['messageId'] != null) {
        _deletedCtrl.add(data['messageId'].toString());
      }
    });

    socket.on('message_edited', (data) {
      if (data is Map) _editedCtrl.add(Map<String, dynamic>.from(data));
    });

    _socket = socket;
  }

  void sendMessage(Map<String, dynamic> payload, void Function(Map<String, dynamic>?) ack) {
    _socket?.emitWithAck('send_message', payload, ack: (response) {
      if (response is Map) {
        ack(Map<String, dynamic>.from(response));
      } else {
        ack(null);
      }
    });
  }

  void editMessage(Map<String, dynamic> payload, void Function(Map<String, dynamic>?) ack) {
    _socket?.emitWithAck('edit_message', payload, ack: (response) {
      if (response is Map) {
        ack(Map<String, dynamic>.from(response));
      } else {
        ack(null);
      }
    });
  }

  void emitTyping(String sender, String receiver) {
    _socket?.emit('typing', {'sender': sender, 'receiver': receiver});
  }

  void emitStopTyping(String sender, String receiver) {
    _socket?.emit('stop_typing', {'sender': sender, 'receiver': receiver});
  }

  void emitSeen(List<String> messageIds, String sender, String receiver) {
    _socket?.emit('message_seen', {
      'messageIds': messageIds,
      'sender': sender,
      'receiver': receiver,
    });
  }

  void emitDeleteForMe(String messageId, String userId) {
    _socket?.emit('delete_for_me', {'messageId': messageId, 'userId': userId});
  }

  void emitDeleteForEveryone(String messageId, String receiver) {
    _socket?.emit('delete_for_everyone', {'messageId': messageId, 'receiver': receiver});
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _currentUserId = null;
  }
}
