import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../data/daret_repository.dart';
import '../domain/daret_models.dart';

class MyDaretsScreen extends ConsumerWidget {
  const MyDaretsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider).languageCode;
    final groupsAsync = ref.watch(daretGroupsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMyDarets)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/create-daret'),
        child: const Icon(Icons.add_rounded),
      ),
      body: groupsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.errorGeneric)),
        data: (groups) {
          if (groups.isEmpty) {
            return Center(child: Text(l10n.dashboardEmptyTitle));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: groups.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final g = groups[index];
              return Card(
                child: ListTile(
                  title: Text(g.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${g.participantCount} ${l10n.tabParticipants} • ${CurrencyFormatter.formatMinor(g.totalPayoutPerCycleMinor, currencyCode: g.currencyCode, locale: locale)}',
                  ),
                  trailing: Chip(label: Text(_statusLabel(l10n, g.status))),
                  onTap: () => context.push('/daret/${g.id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _statusLabel(AppLocalizations l10n, DaretStatus status) {
    switch (status) {
      case DaretStatus.draft:
        return l10n.statusDraft;
      case DaretStatus.active:
        return l10n.statusActive;
      case DaretStatus.paused:
        return l10n.statusPaused;
      case DaretStatus.completed:
        return l10n.statusCompleted;
      case DaretStatus.cancelled:
        return l10n.statusCancelled;
      case DaretStatus.archived:
        return l10n.statusArchived;
    }
  }
}
