import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../daret/data/daret_repository.dart';
import '../../daret/domain/daret_models.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider).languageCode;
    final groupsAsync = ref.watch(daretGroupsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.statsTitle)),
      body: groupsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text(l10n.errorGeneric)),
        data: (groups) {
          final active =
              groups.where((g) => g.status == DaretStatus.active).length;
          final completed =
              groups.where((g) => g.status == DaretStatus.completed).length;
          final totalCommitment = groups.fold<int>(
            0,
            (s, g) => s + g.contributionAmountMinor,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  title: Text(l10n.dashboardActiveGroups),
                  trailing: Text('$active',
                      style: Theme.of(context).textTheme.titleLarge),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  title: Text(l10n.statusCompleted),
                  trailing: Text('$completed',
                      style: Theme.of(context).textTheme.titleLarge),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  title: Text(l10n.dashboardMyContributions),
                  trailing: Text(
                    CurrencyFormatter.formatMinor(totalCommitment, locale: locale),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
