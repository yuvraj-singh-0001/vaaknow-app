import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/socket_service.dart';
import '../../core/storage/secure_store.dart';
import '../games/games_storage.dart';
import 'auth_models.dart';
import 'auth_success_overlay.dart';

enum AuthStatus { initializing, authenticated, unauthenticated, suspended }

class AuthState {
  final AuthStatus status;
  final AppUser? user;
  final String? token;
  final String? suspendedUntil;
  final AuthSuccessEvent? successEvent;

  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.token,
    this.suspendedUntil,
    this.successEvent,
  });

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    String? token,
    String? suspendedUntil,
    AuthSuccessEvent? successEvent,
    bool clearSuccessEvent = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      token: token ?? this.token,
      suspendedUntil: suspendedUntil ?? this.suspendedUntil,
      successEvent:
          clearSuccessEvent ? null : (successEvent ?? this.successEvent),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    ApiClient.onUnauthorized = () => logout();
    ApiClient.onSuspended = (until) {
      SocketService.instance.disconnect();
      state = AuthState(status: AuthStatus.suspended, suspendedUntil: until);
    };
    _bootstrap();
    return const AuthState(status: AuthStatus.initializing);
  }

  Future<void> _bootstrap() async {
    final token = await SecureStore.getToken();
    final cachedUser = await SecureStore.getUser();

    if (token == null || token.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    if (cachedUser != null) {
      final user = AppUser.fromJson(cachedUser);
      SocketService.instance.connect(token: token, userId: user.id);
      state = AuthState(status: AuthStatus.authenticated, user: user, token: token);
    }

    // Refresh fresh profile & ban check from live backend
    try {
      final res = await ApiClient.dio.get('/auth/me');
      final freshMap = (res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
      final freshUser = AppUser.fromJson(freshMap);
      await SecureStore.saveUser(freshUser.toJson());
      SocketService.instance.connect(token: token, userId: freshUser.id);
      state = AuthState(status: AuthStatus.authenticated, user: freshUser, token: token);
    } catch (_) {
      if (state.status == AuthStatus.initializing) {
        await SecureStore.clearSession();
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    }
  }

  Future<String?> login(String emailOrPhone, String password) async {
    try {
      final res = await ApiClient.dio.post('/auth/login', data: {
        'emailOrPhone': emailOrPhone.trim(),
        'password': password,
      });
      final data = res.data as Map<String, dynamic>;
      final token = data['token'].toString();
      final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);

      await SecureStore.saveSession(token, user.toJson());
      SocketService.instance.connect(token: token, userId: user.id);
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        token: token,
        successEvent: AuthSuccessEvent(
          kind: AuthSuccessKind.login,
          firstName: user.firstName,
          id: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      return null;
    } catch (e) {
      return ApiClient.extractError(e, fallback: 'Login failed. Please check credentials.');
    }
  }

  Future<String?> signup({
    required String firstName,
    required String lastName,
    required String emailOrPhone,
    required String password,
    required String dobDay,
    required String dobMonth,
    required String dobYear,
    required String gender,
    required String role,
  }) async {
    try {
      final res = await ApiClient.dio.post('/auth/signup', data: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'emailOrPhone': emailOrPhone.trim(),
        'password': password,
        'dobDay': dobDay,
        'dobMonth': dobMonth,
        'dobYear': dobYear,
        'gender': gender,
        'role': role,
      });
      final data = res.data as Map<String, dynamic>;
      final token = data['token'].toString();
      final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);

      await SecureStore.saveSession(token, user.toJson());
      SocketService.instance.connect(token: token, userId: user.id);
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        token: token,
        successEvent: AuthSuccessEvent(
          kind: AuthSuccessKind.signup,
          firstName: user.firstName,
          id: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      return null;
    } catch (e) {
      return ApiClient.extractError(e, fallback: 'Signup failed. Please try again.');
    }
  }

  Future<void> updateUser(AppUser updated) async {
    await SecureStore.saveUser(updated.toJson());
    state = state.copyWith(user: updated);
  }

  void clearSuccessEvent() {
    if (state.successEvent != null) {
      state = state.copyWith(clearSuccessEvent: true);
    }
  }

  Future<void> logout() async {
    SocketService.instance.disconnect();
    GamesStorage.resetCache();
    await SecureStore.clearSession();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Permanently deletes the signed-in user's account and all associated data.
  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> deleteAccount(String password) async {
    try {
      await ApiClient.dio.delete(
        '/auth/account',
        data: {'password': password},
      );
      SocketService.instance.disconnect();
      GamesStorage.resetCache();
      await SecureStore.clearSession();
      state = const AuthState(status: AuthStatus.unauthenticated);
      return null;
    } catch (e) {
      return ApiClient.extractError(
        e,
        fallback: 'Could not delete account. Please check your password.',
      );
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
