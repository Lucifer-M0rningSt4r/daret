import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _biometricEnabled = false;

  @override
  void initState() {
    super.initState();
    ref
        .read(biometricServiceProvider)
        .isBiometricLockEnabled()
        .then((v) => mounted ? setState(() => _biometricEnabled = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final auth = ref.watch(authControllerProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(auth?.fullName ?? 'Daret User'),
              subtitle: Text(auth?.email ?? l10n.guestBanner),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            title: Text(l10n.language),
            trailing: DropdownButton<String>(
              value: locale.languageCode,
              items: const [
                DropdownMenuItem(value: 'ar', child: Text('العربية')),
                DropdownMenuItem(value: 'fr', child: Text('Français')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (code) {
                if (code != null) {
                  ref.read(localeProvider.notifier).state = Locale(code);
                }
              },
            ),
          ),
          ListTile(
            title: Text(l10n.themeMode),
            trailing: DropdownButton<ThemeMode>(
              value: themeMode,
              items: [
                DropdownMenuItem(
                    value: ThemeMode.system, child: Text(l10n.themeSystem)),
                DropdownMenuItem(
                    value: ThemeMode.light, child: Text(l10n.themeLight)),
                DropdownMenuItem(
                    value: ThemeMode.dark, child: Text(l10n.themeDark)),
              ],
              onChanged: (m) {
                if (m != null) ref.read(themeModeProvider.notifier).state = m;
              },
            ),
          ),
          SwitchListTile(
            title: Text(l10n.biometricLock),
            value: _biometricEnabled,
            onChanged: (val) async {
              await ref
                  .read(biometricServiceProvider)
                  .setBiometricLockEnabled(val);
              setState(() => _biometricEnabled = val);
            },
          ),
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined,
                color: AppColors.accent),
            title: Text(l10n.upgradeToPremium),
            onTap: () => context.push('/premium'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: Text(l10n.signOut),
            onTap: () async {
              await ref.read(authControllerProvider.notifier).signOut();
              if (context.mounted) context.go('/auth');
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined,
                color: AppColors.error),
            title: Text(
              l10n.deleteAccount,
              style: const TextStyle(color: AppColors.error),
            ),
            onTap: () => _confirmDelete(context, l10n),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccount),
        content: Text(l10n.deleteAccountConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteAccount),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(authControllerProvider.notifier).deleteAccount();
      if (context.mounted) context.go('/onboarding');
    }
  }
}
