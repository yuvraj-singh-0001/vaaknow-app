import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/socket_service.dart';
import '../../core/storage/secure_store.dart';
import 'auth_models.dart';

enum AuthStatus { initializing, authenticated, unauthenticated, suspended }

class AuthState {
  final AuthStatus status;
  final AppUser? user;
  final String? token;
  final String? suspendedUntil;

  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.token,
    this.suspendedUntil,
  });

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    String? token,
    String? suspendedUntil,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      token: token ?? this.token,
      suspendedUntil: suspendedUntil ?? this.suspendedUntil,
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
      state = AuthState(status: AuthStatus.authenticated, user: user, token: token);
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
      state = AuthState(status: AuthStatus.authenticated, user: user, token: token);
      return null;
    } catch (e) {
      return ApiClient.extractError(e, fallback: 'Signup failed. Please try again.');
    }
  }

  Future<void> updateUser(AppUser updated) async {
    await SecureStore.saveUser(updated.toJson());
    state = state.copyWith(user: updated);
  }

  Future<void> logout() async {
    SocketService.instance.disconnect();
    await SecureStore.clearSession();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
