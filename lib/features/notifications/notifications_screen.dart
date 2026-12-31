import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/vaaknow_avatar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAndMarkRead();
  }

  Future<void> _loadAndMarkRead() async {
    try {
      final res = await ApiClient.dio.get('/notifications');
      final list = ((res.data as Map<String, dynamic>)['notifications'] as List?) ?? const [];
      if (mounted) {
        setState(() {
          _items = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _loading = false;
        });
      }
      ApiClient.dio.put('/notifications/read').ignore();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearAll() async {
    try {
      await ApiClient.dio.delete('/notifications/clear');
      if (mounted) setState(() => _items.clear());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_items.isNotEmpty)
            TextButton(onPressed: _clearAll, child: const Text('Clear All')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No notifications yet.'))
              : RefreshIndicator(
                  onRefresh: _loadAndMarkRead,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final n = _items[i];
                      final sender = n['sender'] as Map<String, dynamic>? ?? const {};
                      return Card(
                        child: ListTile(
                          leading: VaaknowAvatar(
                            url: sender['avatar']?.toString(),
                            gender: sender['gender']?.toString(),
                            size: 46,
                          ),
                          title: Text(n['message']?.toString() ?? '', style: const TextStyle(fontSize: 14)),
                          subtitle: Text(
                            FormatUtils.relativeTime(n['createdAt']?.toString()),
                            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
