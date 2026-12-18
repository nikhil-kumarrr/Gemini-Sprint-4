import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/platform/share_intent_service.dart';
import '../models/scan_models.dart';

class AuthSession {
  const AuthSession({
    required this.isSignedIn,
    required this.isGuest,
    required this.uid,
    required this.displayName,
    this.email,
    this.bearerToken,
  });

  final bool isSignedIn;
  final bool isGuest;
  final String uid;
  final String displayName;
  final String? email;
  final String? bearerToken;

  static const AuthSession signedOut = AuthSession(
    isSignedIn: false,
    isGuest: true,
    uid: 'guest-local',
    displayName: 'Guest User',
  );
}

final shareIntentServiceProvider = Provider<ShareIntentService>((ref) {
  final svc = ShareIntentService()..initialize();
  ref.onDispose(svc.dispose);
  return svc;
});

final sharedPayloadProvider = StateProvider<SharedPayload?>((ref) => null);

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

class AuthController extends StateNotifier<AuthSession> {
  AuthController(this._api) : super(AuthSession.signedOut);

  final ApiClient _api;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('backend_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _api.updateConfig(baseUrl: savedUrl);
    }

    final signedIn = prefs.getBool('auth_signed_in') ?? false;
    final uid = prefs.getString('auth_uid') ?? 'guest-local';
    final name = prefs.getString('auth_name') ?? 'Guest User';
    final email = prefs.getString('auth_email');
    final isGuest = prefs.getBool('auth_is_guest') ?? true;

    _api.updateConfig(guestId: uid);
    if (signedIn) {
      state = AuthSession(
        isSignedIn: true,
        isGuest: isGuest,
        uid: uid,
        displayName: name,
        email: email,
      );
    }
  }

  Future<void> signInAsGuest() async {
    final prefs = await SharedPreferences.getInstance();
    var uid = prefs.getString('guest_uid');
    if (uid == null || uid.isEmpty) {
      uid = 'guest-${Random().nextInt(900000) + 100000}';
      await prefs.setString('guest_uid', uid);
    }
    await prefs.setBool('auth_signed_in', true);
    await prefs.setBool('auth_is_guest', true);
    await prefs.setString('auth_uid', uid);
    await prefs.setString('auth_name', 'Guest User');
    await prefs.remove('auth_email');

    _api.updateConfig(guestId: uid, bearerToken: null);
    state = AuthSession(
      isSignedIn: true,
      isGuest: true,
      uid: uid,
      displayName: 'Guest User',
    );
  }

  Future<void> signInWithEmail({
    required String email,
    required String displayName,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final uid = 'user-${cleanEmail.replaceAll(RegExp(r'[^a-z0-9]'), '_')}';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auth_signed_in', true);
    await prefs.setBool('auth_is_guest', false);
    await prefs.setString('auth_uid', uid);
    await prefs.setString('auth_name', displayName.trim().isEmpty ? 'FraudShield User' : displayName.trim());
    await prefs.setString('auth_email', cleanEmail);

    _api.updateConfig(guestId: uid, bearerToken: null);
    await _api.updateProfile({
      'display_name': displayName.trim().isEmpty ? 'FraudShield User' : displayName.trim(),
    }).catchError((_) => UserProfile(
          uid: uid,
          email: cleanEmail,
          displayName: displayName,
          isGuest: false,
          preferredLanguage: 'en',
          themeMode: 'light',
          dataRetentionDays: 30,
          saveScanHistory: true,
          saveConversations: true,
          biometricLockEnabled: false,
          notificationsEnabled: true,
        ));

    state = AuthSession(
      isSignedIn: true,
      isGuest: false,
      uid: uid,
      displayName: displayName.trim().isEmpty ? 'FraudShield User' : displayName.trim(),
      email: cleanEmail,
    );
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auth_signed_in', false);
    state = AuthSession.signedOut;
  }

  Future<void> deleteAccount() async {
    await _api.deleteAccount();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_signed_in');
    await prefs.remove('auth_uid');
    await prefs.remove('auth_name');
    await prefs.remove('auth_email');
    await prefs.remove('guest_uid');
    state = AuthSession.signedOut;
  }
}

final authProvider = StateNotifierProvider<AuthController, AuthSession>((ref) {
  return AuthController(ref.watch(apiClientProvider));
});

final onboardingCompleteProvider = StateProvider<bool>((ref) => false);

final languageProvider = StateProvider<String>((ref) => 'en'); // 'en' or 'hi'

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

final demoModeProvider = StateProvider<bool>((ref) => false);

final backendUrlProvider = StateProvider<String>((ref) => AppConfig.apiBaseUrl);

final activeScanResultProvider = StateProvider<ScanResult?>((ref) => null);

final assistantSeedContextProvider = StateProvider<ScanResult?>((ref) => null);

final dashboardAnalyticsProvider = FutureProvider<AnalyticsData>((ref) async {
  ref.watch(authProvider);
  final api = ref.watch(apiClientProvider);
  return api.getAnalytics();
});

final historyListProvider = FutureProvider<List<HistoryRecord>>((ref) async {
  ref.watch(authProvider);
  final api = ref.watch(apiClientProvider);
  return api.getHistory();
});

final userProfileProvider = FutureProvider<UserProfile>((ref) async {
  ref.watch(authProvider);
  final api = ref.watch(apiClientProvider);
  return api.getProfile();
});
