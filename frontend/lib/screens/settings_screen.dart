import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../state/app_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _backendCtrl = TextEditingController();
  bool _biometricLock = false;
  bool _notifications = true;
  int _retentionDays = 30;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    final prefs = await SharedPreferences.getInstance();
    _nameCtrl.text = auth.displayName;
    _backendCtrl.text = ref.read(apiClientProvider).baseUrl;
    _biometricLock = prefs.getBool('biometric_lock') ?? false;
    _notifications = prefs.getBool('notifications_enabled') ?? true;
    _retentionDays = prefs.getInt('retention_days') ?? 30;
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value && !kIsWeb) {
      final localAuth = LocalAuthentication();
      final supported = await localAuth.isDeviceSupported();
      if (!supported) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometric authentication is not supported on this device.')),
          );
        }
        return;
      }
      final ok = await localAuth.authenticate(
        localizedReason: 'Confirm identity to enable FraudShield AI app lock',
      );
      if (!ok) return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_lock', value);
    setState(() => _biometricLock = value);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _backendCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(languageProvider);
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile, Privacy & Settings')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Profile', style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(labelText: 'Display Name'),
                            ),
                            const SizedBox(height: 8),
                            Text('Account ID: ${auth.uid}', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: () async {
                                await ref.read(apiClientProvider).updateProfile({
                                  'display_name': _nameCtrl.text.trim(),
                                  'preferred_language': lang,
                                  'theme_mode': themeMode == ThemeMode.dark ? 'dark' : 'light',
                                  'data_retention_days': _retentionDays,
                                  'biometric_lock_enabled': _biometricLock,
                                  'notifications_enabled': _notifications,
                                });
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Profile & preferences saved.')),
                                );
                              },
                              child: const Text('Save Profile'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            title: const Text('Language'),
                            trailing: SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'en', label: Text('English')),
                                ButtonSegment(value: 'hi', label: Text('हिंदी')),
                              ],
                              selected: {lang},
                              onSelectionChanged: (s) async {
                                final chosen = s.first;
                                ref.read(languageProvider.notifier).state = chosen;
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setString('preferred_language', chosen);
                              },
                            ),
                          ),
                          SwitchListTile(
                            title: const Text('Dark Mode'),
                            value: themeMode == ThemeMode.dark,
                            onChanged: (v) async {
                              ref.read(themeModeProvider.notifier).state =
                                  v ? ThemeMode.dark : ThemeMode.light;
                              final prefs = await SharedPreferences.getInstance();
                              await prefs.setString('theme_mode', v ? 'dark' : 'light');
                            },
                          ),
                          SwitchListTile(
                            title: const Text('Biometric App Lock'),
                            subtitle: const Text('Protect scan history on supported Android devices'),
                            value: _biometricLock,
                            onChanged: _toggleBiometric,
                          ),
                          SwitchListTile(
                            title: const Text('Security Tip Notifications'),
                            value: _notifications,
                            onChanged: (v) async {
                              final prefs = await SharedPreferences.getInstance();
                              await prefs.setBool('notifications_enabled', v);
                              setState(() => _notifications = v);
                            },
                          ),
                          ListTile(
                            title: const Text('Data Retention Window'),
                            trailing: DropdownButton<int>(
                              value: _retentionDays,
                              items: const [
                                DropdownMenuItem(value: 7, child: Text('7 days')),
                                DropdownMenuItem(value: 30, child: Text('30 days')),
                                DropdownMenuItem(value: 90, child: Text('90 days')),
                              ],
                              onChanged: (v) async {
                                if (v == null) return;
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setInt('retention_days', v);
                                setState(() => _retentionDays = v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Backend Endpoint (Localhost / Cloud Run)',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _backendCtrl,
                              decoration: const InputDecoration(
                                labelText: 'API Base URL',
                                hintText: 'http://localhost:8000',
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () async {
                                final url = _backendCtrl.text.trim();
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setString('backend_url', url);
                                ref.read(apiClientProvider).updateConfig(baseUrl: url);
                                ref.read(backendUrlProvider.notifier).state = url;
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Backend URL updated to $url')),
                                );
                              },
                              child: const Text('Apply Backend URL'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.privacy_tip_outlined),
                            title: const Text('Privacy & Data Handling'),
                            subtitle: const Text(
                              'OTPs, PINs, CVVs, and full card numbers are masked. Original screenshots are never permanently stored by default.',
                            ),
                          ),
                          ListTile(
                            leading: const Icon(Icons.science_outlined),
                            title: const Text('Model Transparency'),
                            subtitle: const Text(
                              'ML Transaction Lab uses the preserved ULB 2013 credit-card Logistic Regression pipeline separately from Gemini scam analysis.',
                            ),
                          ),
                          const ListTile(
                            leading: Icon(Icons.info_outline),
                            title: Text(AppConfig.appName),
                            subtitle: Text('${AppConfig.tagline}\nDeveloper: ${AppConfig.developerCredit}'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ref.read(authProvider.notifier).signOut();
                        if (!context.mounted) return;
                        context.go('/auth');
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Sign Out'),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete Account & All Data?'),
                            content: const Text(
                              'This permanently deletes your stored scans, preferences, and conversations.',
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await ref.read(authProvider.notifier).deleteAccount();
                          if (!context.mounted) return;
                          context.go('/auth');
                        }
                      },
                      icon: const Icon(Icons.delete_forever_rounded),
                      label: const Text('Delete Account'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
