import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/export_service.dart';
import '../../../core/services/whatsapp_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../monetization/data/monetization_service.dart';
import '../data/daret_repository.dart';
import '../domain/daret_models.dart';

class DaretDetailScreen extends ConsumerWidget {
  const DaretDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider).languageCode;
    final bundleAsync = ref.watch(groupBundleProvider(groupId));

    return bundleAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
          appBar: AppBar(), body: Center(child: Text(l10n.errorGeneric))),
      data: (bundle) {
        if (bundle == null) {
          return Scaffold(
              appBar: AppBar(), body: Center(child: Text(l10n.errorGeneric)));
        }

        final group = bundle.group;
        final totalExpected = bundle.contributions
            .fold<int>(0, (s, c) => s + c.expectedAmountMinor);
        final totalCollected =
            bundle.contributions.fold<int>(0, (s, c) => s + c.paidAmountMinor);
        final completionRatio =
            totalExpected == 0 ? 0.0 : (totalCollected / totalExpected).clamp(0.0, 1.0);

        return DefaultTabController(
          length: 6,
          child: Scaffold(
            appBar: AppBar(
              title: Text(group.name),
              actions: [
                IconButton(
                  tooltip: l10n.exportPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () async {
                    if (!ref.read(isPremiumProvider)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.premiumRequired)),
                      );
                      return;
                    }
                    await ExportService.exportGroupPdf(bundle, locale: locale);
                  },
                ),
                IconButton(
                  tooltip: l10n.exportCsv,
                  icon: const Icon(Icons.table_chart_outlined),
                  onPressed: () async {
                    if (!ref.read(isPremiumProvider)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.premiumRequired)),
                      );
                      return;
                    }
                    await ExportService.exportGroupCsv(bundle);
                  },
                ),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabs: [
                  Tab(text: l10n.tabOverview),
                  Tab(text: l10n.tabParticipants),
                  Tab(text: l10n.tabTracker),
                  Tab(text: l10n.tabSchedule),
                  Tab(text: l10n.tabActivity),
                  Tab(text: l10n.tabSettings),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // 1. Overview
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${(completionRatio * 100).toStringAsFixed(0)}%',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(value: completionRatio),
                            const SizedBox(height: 14),
                            Text(
                              '${CurrencyFormatter.formatMinor(totalCollected, currencyCode: group.currencyCode, locale: locale)} / ${CurrencyFormatter.formatMinor(totalExpected, currencyCode: group.currencyCode, locale: locale)}',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                // 2. Participants
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: bundle.participants.length,
                  itemBuilder: (ctx, i) {
                    final p = bundle.participants[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${p.payoutPosition}')),
                        title: Text(p.displayName),
                        subtitle: Text(p.type.name),
                        trailing: IconButton(
                          tooltip: l10n.sendWhatsAppReminder,
                          icon: const Icon(Icons.chat_outlined),
                          onPressed: () {
                            final msg = l10n.whatsAppReminderTemplate(
                              p.displayName,
                              group.name,
                              CurrencyFormatter.formatMinor(
                                group.contributionAmountMinor,
                                currencyCode: group.currencyCode,
                                locale: locale,
                              ),
                              DateFormat.yMMMd(locale).format(DateTime.now()),
                            );
                            WhatsAppService.openChatWithMessage(
                              phoneNumber: p.phoneNumber,
                              message: msg,
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
                // 3. Contribution Tracker
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: bundle.contributions.length,
                  itemBuilder: (ctx, i) {
                    final c = bundle.contributions[i];
                    final participant = bundle.participants.firstWhere(
                      (p) => p.id == c.participantId,
                      orElse: () => DaretParticipant(
                        id: c.participantId,
                        groupId: group.id,
                        displayName: 'Participant',
                        payoutPosition: 1,
                      ),
                    );
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(participant.displayName),
                        subtitle: Text(
                          '${CurrencyFormatter.formatMinor(c.paidAmountMinor, locale: locale)} / ${CurrencyFormatter.formatMinor(c.expectedAmountMinor, locale: locale)} • ${c.status.name}',
                        ),
                        trailing: c.status == ContributionStatus.paid
                            ? const Icon(Icons.check_circle, color: AppColors.success)
                            : FilledButton.tonal(
                                onPressed: () => _recordPaymentDialog(
                                    context, ref, l10n, c),
                                child: Text(l10n.recordPayment),
                              ),
                      ),
                    );
                  },
                ),
                // 4. Payout Schedule
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: bundle.payouts.length,
                  itemBuilder: (ctx, i) {
                    final po = bundle.payouts[i];
                    final recipient = bundle.participants.firstWhere(
                      (p) => p.id == po.recipientParticipantId,
                      orElse: () => DaretParticipant(
                        id: po.recipientParticipantId,
                        groupId: group.id,
                        displayName: 'Recipient',
                        payoutPosition: i + 1,
                      ),
                    );
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(recipient.displayName),
                        subtitle: Text(
                          '${DateFormat.yMMMd(locale).format(po.scheduledDate)} • ${CurrencyFormatter.formatMinor(po.expectedAmountMinor, locale: locale)} • ${po.status.name}',
                        ),
                        trailing: po.confirmedAt != null
                            ? const Icon(Icons.verified, color: AppColors.success)
                            : OutlinedButton(
                                onPressed: () async {
                                  final collected = bundle.contributions
                                      .where((c) => c.cycleId == po.cycleId)
                                      .fold<int>(0, (s, c) => s + c.paidAmountMinor);
                                  await ref
                                      .read(daretRepositoryProvider)
                                      .confirmPayout(
                                        payout: po,
                                        actualCollectedMinor: collected,
                                        paidAmountMinor: collected > 0
                                            ? collected
                                            : po.expectedAmountMinor,
                                        confirmedByUserId: ref
                                                .read(authControllerProvider)
                                                .valueOrNull
                                                ?.userId ??
                                            'local',
                                      );
                                  ref.invalidate(groupBundleProvider(groupId));
                                },
                                child: Text(l10n.confirmPayout),
                              ),
                      ),
                    );
                  },
                ),
                // 5. Activity
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: bundle.payments.length,
                  itemBuilder: (ctx, i) {
                    final pay = bundle.payments[i];
                    return ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(CurrencyFormatter.formatMinor(
                        pay.amountMinor,
                        locale: locale,
                      )),
                      subtitle: Text(
                        '${pay.paymentMethod} • ${DateFormat.yMMMd(locale).format(pay.paymentDate)}',
                      ),
                    );
                  },
                ),
                // 6. Settings
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: DaretStatus.values.map((s) {
                    return RadioListTile<DaretStatus>(
                      title: Text(s.name),
                      value: s,
                      groupValue: group.status,
                      onChanged: (val) async {
                        if (val == null) return;
                        await ref
                            .read(daretRepositoryProvider)
                            .updateGroupStatus(group.id, val);
                        ref.invalidate(groupBundleProvider(groupId));
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _recordPaymentDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ExpectedContribution contrib,
  ) async {
    final amountCtrl = TextEditingController(
      text: (contrib.remainingAmountMinor / 100).toStringAsFixed(0),
    );
    String method = 'cash';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.recordPayment),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.amount),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: method,
              items: [
                DropdownMenuItem(value: 'cash', child: Text(l10n.paymentMethodCash)),
                DropdownMenuItem(
                    value: 'bank_transfer',
                    child: Text(l10n.paymentMethodTransfer)),
                DropdownMenuItem(
                    value: 'mobile_wallet',
                    child: Text(l10n.paymentMethodWallet)),
              ],
              onChanged: (v) => method = v ?? 'cash',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              final minor = CurrencyFormatter.parseMajorToMinor(amountCtrl.text);
              if (minor <= 0) return;
              Navigator.pop(ctx);
              final auth = ref.read(authControllerProvider).valueOrNull;
              await ref.read(daretRepositoryProvider).recordPayment(
                    contribution: contrib,
                    amountMinor: minor,
                    recordedByUserId: auth?.userId ?? 'local',
                    paymentMethod: method,
                    isGuest: auth?.isGuest ?? true,
                  );
              ref.invalidate(groupBundleProvider(groupId));
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    amountCtrl.dispose();
  }
}
