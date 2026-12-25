import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_utils.dart';
import '../../contributions/domain/contribution_engine.dart';
import '../../monetization/data/monetization_service.dart';
import '../data/daret_repository.dart';
import '../domain/daret_models.dart';

class CreateDaretWizardScreen extends ConsumerStatefulWidget {
  const CreateDaretWizardScreen({super.key});

  @override
  ConsumerState<CreateDaretWizardScreen> createState() =>
      _CreateDaretWizardScreenState();
}

class _CreateDaretWizardScreenState
    extends ConsumerState<CreateDaretWizardScreen> {
  static const _uuid = Uuid();
  int _step = 0;
  bool _isSubmitting = false;

  // Step 1
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final String _currency = 'MAD';
  Color _selectedColor = AppColors.primary;
  DateTime _startDate = DateTime.now();

  // Step 2
  int _participantCount = 6;
  final _amountCtrl = TextEditingController(text: '1000');
  PaymentFrequency _frequency = PaymentFrequency.monthly;
  int _customDays = 10;
  final int _deadlineDay = 5;
  final int _graceDays = 3;

  // Step 3 & 4
  final List<DaretParticipant> _participants = [];
  final _pNameCtrl = TextEditingController();
  final _pPhoneCtrl = TextEditingController();
  final String _draftGroupId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _syncParticipantSlots(_participantCount);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    _pNameCtrl.dispose();
    _pPhoneCtrl.dispose();
    super.dispose();
  }

  void _syncParticipantSlots(int count) {
    if (_participants.length < count) {
      for (var i = _participants.length; i < count; i++) {
        _participants.add(
          DaretParticipant(
            id: _uuid.v4(),
            groupId: _draftGroupId,
            displayName: 'Participant ${i + 1}',
            payoutPosition: i + 1,
          ),
        );
      }
    } else if (_participants.length > count) {
      _participants.removeRange(count, _participants.length);
    }
  }

  int get _amountMinor => CurrencyFormatter.parseMajorToMinor(_amountCtrl.text);

  DateTime get _estimatedEndDate => DaretDateUtils.computeCycleDate(
        startDate: _startDate,
        cycleIndex: (_participantCount - 1).clamp(0, 100),
        frequency: _frequency.name,
        customIntervalDays: _customDays,
      );

  Future<void> _activate() async {
    final l10n = AppLocalizations.of(context);
    final auth = ref.read(authControllerProvider).valueOrNull;
    final isPremium = ref.read(isPremiumProvider);
    final existingGroups =
        ref.read(daretGroupsStreamProvider).valueOrNull ?? [];
    final activeCount =
        existingGroups.where((g) => g.status == DaretStatus.active).length;

    if (!isPremium && activeCount >= AppConfig.freeMaxActiveGroups) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.premiumRequired)),
      );
      context.push('/premium');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final now = DateTime.now().toUtc();
      final hex =
          '#${_selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      final group = DaretGroup(
        id: _draftGroupId,
        organizerId: auth?.userId ?? 'guest-local',
        name: _nameCtrl.text.trim().isEmpty ? 'Daret' : _nameCtrl.text.trim(),
        description:
            _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        colorHex: hex,
        currencyCode: _currency,
        startDate: _startDate,
        participantCount: _participants.length,
        contributionAmountMinor: _amountMinor > 0 ? _amountMinor : 100000,
        frequency: _frequency,
        customIntervalDays:
            _frequency == PaymentFrequency.custom ? _customDays : null,
        paymentDeadlineDay: _deadlineDay,
        gracePeriodDays: _graceDays,
        status: DaretStatus.active,
        settingsLockedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(daretRepositoryProvider).createAndActivateGroup(
            group: group,
            participants: _participants,
            isGuest: auth?.isGuest ?? true,
          );

      if (mounted) {
        context.go('/daret/${group.id}');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider).languageCode;
    final isPremium = ref.watch(isPremiumProvider);
    final maxParticipants =
        isPremium ? 50 : AppConfig.freeMaxParticipantsPerGroup;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.createDaretTitle)),
      body: Stepper(
        type: StepperType.horizontal,
        currentStep: _step,
        onStepContinue: () {
          if (_step < 4) {
            setState(() => _step += 1);
          } else {
            _activate();
          }
        },
        onStepCancel: () {
          if (_step > 0) setState(() => _step -= 1);
        },
        controlsBuilder: (context, details) {
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : details.onStepContinue,
                    child: Text(_step == 4 ? l10n.confirmActivateDaret : l10n.btnNext),
                  ),
                ),
                if (_step > 0) ...[
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: details.onStepCancel,
                    child: Text(l10n.cancel),
                  ),
                ],
              ],
            ),
          );
        },
        steps: [
          Step(
            title: const Text('1'),
            isActive: _step >= 0,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.stepGroupInfo,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(labelText: l10n.groupName),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: l10n.groupDescription),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  children: AppColors.groupSwatches.map((c) {
                    final selected = c == _selectedColor;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = c),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: c,
                        child: selected
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.startDate),
                  subtitle: Text(DateFormat.yMMMd(locale).format(_startDate)),
                  trailing: const Icon(Icons.calendar_today_rounded),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _startDate,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setState(() => _startDate = picked);
                  },
                ),
              ],
            ),
          ),
          Step(
            title: const Text('2'),
            isActive: _step >= 1,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.stepContributionSettings,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('${l10n.participantCount}: $_participantCount'),
                    Expanded(
                      child: Slider(
                        value: _participantCount.toDouble(),
                        min: 2,
                        max: maxParticipants.toDouble(),
                        divisions: maxParticipants - 2,
                        onChanged: (v) {
                          setState(() {
                            _participantCount = v.round();
                            _syncParticipantSlots(_participantCount);
                          });
                        },
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.contributionAmount,
                    suffixText: _currency,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<PaymentFrequency>(
                  value: _frequency,
                  decoration: InputDecoration(labelText: l10n.frequency),
                  items: [
                    DropdownMenuItem(
                        value: PaymentFrequency.weekly,
                        child: Text(l10n.freqWeekly)),
                    DropdownMenuItem(
                        value: PaymentFrequency.biweekly,
                        child: Text(l10n.freqBiweekly)),
                    DropdownMenuItem(
                        value: PaymentFrequency.monthly,
                        child: Text(l10n.freqMonthly)),
                    DropdownMenuItem(
                        value: PaymentFrequency.custom,
                        child: Text(l10n.freqCustom)),
                  ],
                  onChanged: (v) =>
                      setState(() => _frequency = v ?? PaymentFrequency.monthly),
                ),
                if (_frequency == PaymentFrequency.custom) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: '$_customDays',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l10n.customDays),
                    onChanged: (v) =>
                        setState(() => _customDays = int.tryParse(v) ?? 10),
                  ),
                ],
                const SizedBox(height: 16),
                Card(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _CalcRow(
                          label: l10n.totalPayoutPerCycle,
                          value: CurrencyFormatter.formatMinor(
                            _participantCount * _amountMinor,
                            currencyCode: _currency,
                            locale: locale,
                          ),
                        ),
                        _CalcRow(
                          label: l10n.totalCycles,
                          value: '$_participantCount',
                        ),
                        _CalcRow(
                          label: l10n.estimatedEndDate,
                          value: DateFormat.yMMMd(locale)
                              .format(_estimatedEndDate),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Step(
            title: const Text('3'),
            isActive: _step >= 2,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.stepParticipants,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ..._participants.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(child: Text('${idx + 1}')),
                    title: TextFormField(
                      initialValue: p.displayName,
                      decoration: InputDecoration(labelText: l10n.participantName),
                      onChanged: (val) {
                        _participants[idx] = p.copyWith(displayName: val);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          Step(
            title: const Text('4'),
            isActive: _step >= 3,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.stepPayoutOrder,
                        style: Theme.of(context).textTheme.titleMedium),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          final randomized =
                              DaretFinancialEngine.randomizePayoutOrder(
                                  _participants);
                          _participants
                            ..clear()
                            ..addAll(randomized);
                        });
                      },
                      icon: const Icon(Icons.shuffle_rounded),
                      label: Text(l10n.orderRandom),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 300,
                  child: ReorderableListView.builder(
                    itemCount: _participants.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _participants.removeAt(oldIndex);
                        _participants.insert(newIndex, item);
                        for (var i = 0; i < _participants.length; i++) {
                          _participants[i] =
                              _participants[i].copyWith(payoutPosition: i + 1);
                        }
                      });
                    },
                    itemBuilder: (context, index) {
                      final p = _participants[index];
                      return ListTile(
                        key: ValueKey(p.id),
                        leading: CircleAvatar(child: Text('${index + 1}')),
                        title: Text(p.displayName),
                        trailing: const Icon(Icons.drag_handle_rounded),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Step(
            title: const Text('5'),
            isActive: _step >= 4,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.stepReview,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                _CalcRow(label: l10n.groupName, value: _nameCtrl.text.isEmpty ? 'Daret' : _nameCtrl.text),
                _CalcRow(label: l10n.participantCount, value: '${_participants.length}'),
                _CalcRow(
                  label: l10n.contributionAmount,
                  value: CurrencyFormatter.formatMinor(_amountMinor, locale: locale),
                ),
                _CalcRow(
                  label: l10n.totalPayoutPerCycle,
                  value: CurrencyFormatter.formatMinor(
                      _participants.length * _amountMinor,
                      locale: locale),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.lockedSettingsWarning,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.warning,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalcRow extends StatelessWidget {
  const _CalcRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
