import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_config.dart';
import '../data/monetization_service.dart';

class PremiumPaywallScreen extends ConsumerWidget {
  const PremiumPaywallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sub = ref.watch(subscriptionProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.upgradeToPremium)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (!AppConfig.enableLiveMonetization)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                l10n.testModeNotice,
                style: const TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Card(
            child: ListTile(
              title: Text(l10n.premiumMonthlyPrice,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: FilledButton(
                onPressed: sub.isLoading
                    ? null
                    : () => ref
                        .read(subscriptionProvider.notifier)
                        .purchaseSubscription(AppConfig.premiumMonthlyProductId),
                child: Text(l10n.upgradeToPremium),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: Text(l10n.premiumYearlyPrice,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: FilledButton(
                onPressed: sub.isLoading
                    ? null
                    : () => ref
                        .read(subscriptionProvider.notifier)
                        .purchaseSubscription(AppConfig.premiumYearlyProductId),
                child: Text(l10n.upgradeToPremium),
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: sub.isLoading
                ? null
                : () =>
                    ref.read(subscriptionProvider.notifier).restorePurchases(),
            child: Text(l10n.restorePurchases),
          ),
        ],
      ),
    );
  }
}
