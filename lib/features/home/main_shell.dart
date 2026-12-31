import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../auth/auth_provider.dart';
import '../chat/conversations_screen.dart';
import '../feed/feed_screen.dart';
import '../friends/friends_screen.dart';
import '../profile/profile_screen.dart';
import '../reels/reels_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;
  int _unreadChats = 0;
  // Lazy-mount tabs so heavy screens like ReelsScreen (ExoPlayer video decoders)
  // never initialize during app startup or while the splash animation is playing.
  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    _fetchUnreadChats();
  }

  Future<void> _fetchUnreadChats() async {
    try {
      final res = await ApiClient.dio.get('/chat/unread-count');
      if (mounted) {
        setState(() {
          _unreadChats = ((res.data as Map<String, dynamic>)['unreadCount'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isParent = ref.watch(authProvider).user?.isParent ?? false;

    final pages = <Widget>[
      const FeedScreen(),
      _visitedTabs.contains(1)
          ? ReelsScreen(isVisible: _index == 1)
          : const SizedBox.shrink(),
      if (!isParent)
        _visitedTabs.contains(2)
            ? const FriendsScreen()
            : const SizedBox.shrink(),
      if (!isParent)
        _visitedTabs.contains(3)
            ? ConversationsScreen(
                onUnreadChanged: (count) {
                  if (mounted) setState(() => _unreadChats = count);
                },
              )
            : const SizedBox.shrink(),
      _visitedTabs.contains(isParent ? 2 : 4)
          ? const ProfileScreen()
          : const SizedBox.shrink(),
    ];

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      const NavigationDestination(
        icon: Icon(Icons.play_circle_outline_rounded),
        selectedIcon: Icon(Icons.play_circle_rounded),
        label: 'Reels',
      ),
      if (!isParent)
        const NavigationDestination(
          icon: Icon(Icons.people_outline_rounded),
          selectedIcon: Icon(Icons.people_rounded),
          label: 'Mitra',
        ),
      if (!isParent)
        NavigationDestination(
          icon: Badge(
            isLabelVisible: _unreadChats > 0,
            label: Text(_unreadChats > 9 ? '9+' : '$_unreadChats'),
            child: const Icon(Icons.chat_bubble_outline_rounded),
          ),
          selectedIcon: Badge(
            isLabelVisible: _unreadChats > 0,
            label: Text(_unreadChats > 9 ? '9+' : '$_unreadChats'),
            child: const Icon(Icons.chat_bubble_rounded),
          ),
          label: 'Chats',
        ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profile',
      ),
    ];

    final safeIndex = _index >= pages.length ? 0 : _index;

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) {
          setState(() {
            _index = i;
            _visitedTabs.add(i);
          });
          if (!isParent && i == 3) _fetchUnreadChats();
        },
        destinations: destinations,
      ),
    );
  }
}
