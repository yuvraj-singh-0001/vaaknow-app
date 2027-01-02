import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../auth/auth_provider.dart';
import '../profile/profile_screen.dart';

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _searchCtrl = TextEditingController();
  final List<AppUser> _requests = [];
  final List<AppUser> _users = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    await Future.wait([_loadRequests(), _loadUsers(1, replace: true)]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadRequests() async {
    try {
      final res = await ApiClient.dio.get('/friends/requests');
      final raw = ((res.data as Map<String, dynamic>)['requests'] as List?) ?? const [];
      if (mounted) {
        setState(() {
          _requests
            ..clear()
            ..addAll(raw.map((e) {
              final m = e as Map<String, dynamic>;
              return AppUser.fromJson(m['requester'] as Map<String, dynamic>);
            }));
        });
      }
    } catch (_) {}
  }

  Future<void> _loadUsers(int page, {required bool replace}) async {
    if (!replace) setState(() => _loadingMore = true);
    try {
      final query = _search.isNotEmpty ? '&search=${Uri.encodeQueryComponent(_search)}' : '';
      final res = await ApiClient.dio.get('/users?page=$page&limit=30$query');
      final data = res.data as Map<String, dynamic>;
      final items = ((data['users'] as List?) ?? const [])
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        if (replace) {
          _users
            ..clear()
            ..addAll(items);
        } else {
          final ids = _users.map((u) => u.id).toSet();
          _users.addAll(items.where((u) => !ids.contains(u.id)));
        }
        _page = page;
        _hasMore = data['hasMore'] == true;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _action(String userId, String action, String newStatus) async {
    final prevUsers = List<AppUser>.from(_users);
    final prevReqs = List<AppUser>.from(_requests);

    setState(() {
      if (action == 'accept' || action == 'reject') {
        _requests.removeWhere((u) => u.id == userId);
      }
      final idx = _users.indexWhere((u) => u.id == userId);
      if (idx != -1) _users[idx] = _users[idx].copyWith(status: newStatus);
    });

    try {
      if (action == 'add') {
        await ApiClient.dio.post('/friends/request/$userId');
      } else if (action == 'accept') {
        await ApiClient.dio.put('/friends/accept/$userId');
      } else if (action == 'reject') {
        await ApiClient.dio.delete('/friends/reject/$userId');
      } else if (action == 'cancel') {
        await ApiClient.dio.delete('/friends/cancel/$userId');
      } else if (action == 'unfriend') {
        await ApiClient.dio.delete('/friends/unfriend/$userId');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _users
            ..clear()
            ..addAll(prevUsers);
          _requests
            ..clear()
            ..addAll(prevReqs);
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isParent = ref.watch(authProvider).user?.isParent ?? false;
    final suggestions = _users.where((u) => u.status == 'none' || u.status == 'request_sent').toList();
    final friends = _users.where((u) => u.status == 'friends').toList();

    return DefaultTabController(
      length: 3,
      initialIndex: 1, // Open Suggestions tab by default
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mitra'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(102),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (val) {
                      _search = val.trim();
                      _loadUsers(1, replace: true);
                    },
                    decoration: InputDecoration(
                      hintText: 'Search users by name...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchCtrl.clear();
                                _search = '';
                                _loadUsers(1, replace: true);
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                TabBar(
                  tabs: [
                    Tab(text: 'Requests (${_requests.length})'),
                    const Tab(text: 'Suggestions'),
                    Tab(text: 'All Mitra (${friends.length})'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildRequestsTab(isParent),
                  _buildUsersList(suggestions, isParent, isFriendsTab: false),
                  _buildUsersList(friends, isParent, isFriendsTab: true),
                ],
              ),
      ),
    );
  }

  Widget _buildRequestsTab(bool isParent) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _requests.isEmpty
          ? const Center(child: Text('No pending Mitra requests.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _requests.length,
              itemBuilder: (_, i) {
                final u = _requests[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: u.id))),
                    leading: VaaknowAvatar(url: u.avatar, gender: u.gender, size: 50),
                    title: Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: isParent ? null : () => _action(u.id, 'accept', 'friends'),
                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                            child: const Text('Confirm'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isParent ? null : () => _action(u.id, 'reject', 'none'),
                            child: const Text('Delete'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildUsersList(List<AppUser> list, bool isParent, {required bool isFriendsTab}) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: list.isEmpty && !_hasMore
          ? Center(child: Text(isFriendsTab ? 'You have no Mitra yet.' : 'No more suggestions.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length + (_hasMore ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == list.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: OutlinedButton(
                        onPressed: _loadingMore ? null : () => _loadUsers(_page + 1, replace: false),
                        child: Text(_loadingMore ? 'Loading...' : 'Load More Users'),
                      ),
                    ),
                  );
                }

                final u = list[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: u.id))),
                    leading: VaaknowAvatar(
                      url: u.avatar,
                      gender: u.gender,
                      size: 48,
                      showOnline: isFriendsTab,
                      isOnline: u.isOnline,
                    ),
                    title: Row(
                      children: [
                        Flexible(child: Text(u.fullName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                        if (u.showVerified) ...[const SizedBox(width: 4), const VerifiedBadge(size: 15)],
                      ],
                    ),
                    trailing: isFriendsTab
                        ? OutlinedButton(
                            onPressed: isParent ? null : () => _action(u.id, 'unfriend', 'none'),
                            child: const Text('Unfriend'),
                          )
                        : u.status == 'request_sent'
                            ? OutlinedButton(
                                onPressed: isParent ? null : () => _action(u.id, 'cancel', 'none'),
                                child: const Text('Cancel'),
                              )
                            : FilledButton(
                                onPressed: isParent ? null : () => _action(u.id, 'add', 'request_sent'),
                                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                                child: const Text('Add Mitra'),
                              ),
                  ),
                );
              },
            ),
    );
  }
}
