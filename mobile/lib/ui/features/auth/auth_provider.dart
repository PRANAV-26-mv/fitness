import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache_service.dart';
import '../../../core/storage/secure_storage.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../domain/models/user_models.dart';

final serviceBlockedMessageProvider = StateProvider<String?>((ref) => null);

final tokenStorageProvider = Provider((ref) => SecureTokenStorage());
final localCacheProvider = Provider((ref) => LocalCacheService());

final apiClientProvider = Provider((ref) {
  return ApiClient(
    tokenStorage: ref.watch(tokenStorageProvider),
    onServiceStopped: (msg) {
      ref.read(serviceBlockedMessageProvider.notifier).state = msg;
    },
  );
});

final authRepositoryProvider = Provider((ref) {
  return AuthRepository(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

class AuthState {
  const AuthState({
    this.isInitialized = false,
    this.isLoading = false,
    this.user,
    this.profile,
    this.error,
  });

  final bool isInitialized;
  final bool isLoading;
  final UserModel? user;
  final ProfileModel? profile;
  final String? error;

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    bool? isInitialized,
    bool? isLoading,
    UserModel? user,
    ProfileModel? profile,
    String? error,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : (user ?? this.user),
      profile: clearUser ? null : (profile ?? this.profile),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._repo, this._ref) : super(const AuthState());

  final AuthRepository _repo;
  final Ref _ref;

  Future<void> initialize() async {
    if (state.isInitialized) return;
    final user = await _repo.restoreSession();
    ProfileModel? profile;
    if (user != null) {
      try {
        profile = await _repo.getProfile();
      } catch (_) {}
    } else {
      // Check global service status on startup even before login
      try {
        final res = await _ref.read(apiClientProvider).raw.get('/health');
        final data = res.data as Map;
        if (data['service_enabled'] == false) {
          _ref.read(serviceBlockedMessageProvider.notifier).state =
              data['maintenance_message']?.toString() ??
                  'FitLife AI is temporarily paused for an app update.';
        }
      } catch (_) {}
    }
    state = state.copyWith(
      isInitialized: true,
      user: user,
      profile: profile,
      clearUser: user == null,
    );
  }

  Future<void> refreshCurrentUser() async {
    if (!state.isAuthenticated) return;
    try {
      final user = await _repo.restoreSession();
      if (user != null && mounted) {
        state = state.copyWith(user: user);
      }
    } catch (_) {}
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.login(email: email, password: password);
      final profile = await _repo.getProfile();
      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        user: user,
        profile: profile,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _repo.extractError(e));
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.signInWithGoogle();
      final profile = await _repo.getProfile();
      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        user: user,
        profile: profile,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _repo.extractError(e));
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    String language = 'en',
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.register(
        email: email,
        password: password,
        fullName: fullName,
        language: language,
      );
      final profile = await _repo.getProfile();
      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        user: user,
        profile: profile,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _repo.extractError(e));
      return false;
    }
  }

  Future<bool> completeOnboarding(Map<String, dynamic> payload) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final profile = await _repo.submitOnboarding(payload);
      final updatedUser = state.user == null
          ? null
          : UserModel(
              id: state.user!.id,
              email: state.user!.email,
              fullName: state.user!.fullName,
              authProvider: state.user!.authProvider,
              onboardingCompleted: true,
              preferredLanguage: state.user!.preferredLanguage,
              themeMode: state.user!.themeMode,
              emergencyContactName: state.user!.emergencyContactName,
              emergencyContactPhone: state.user!.emergencyContactPhone,
            );
      state = state.copyWith(
        isLoading: false,
        user: updatedUser,
        profile: profile,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _repo.extractError(e));
      return false;
    }
  }

  Future<void> refreshProfile() async {
    if (!state.isAuthenticated) return;
    try {
      final profile = await _repo.getProfile();
      state = state.copyWith(profile: profile);
    } catch (_) {}
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AuthState(isInitialized: true);
  }

  Future<void> deleteAccount() async {
    if (state.user?.isSuperAdmin == true) {
      throw Exception('Protected Super Admin account cannot be deleted.');
    }
    await _repo.deleteAccount();
    state = const AuthState(isInitialized: true);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider), ref);
});
