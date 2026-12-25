import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../daret/data/daret_repository.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  String? _selectedGroupId;
  bool _isMonthView = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider).languageCode;
    final groupsAsync = ref.watch(daretGroupsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.calendarTitle),
        actions: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(l10n.calendarMonthView)),
              ButtonSegment(value: false, label: Text(l10n.calendarListView)),
            ],
            selected: {_isMonthView},
            onSelectionChanged: (s) => setState(() => _isMonthView = s.first),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: groupsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text(l10n.errorGeneric)),
        data: (groups) {
          final filtered = _selectedGroupId == null
              ? groups
              : groups.where((g) => g.id == _selectedGroupId).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: DropdownButtonFormField<String?>(
                  value: _selectedGroupId,
                  decoration: InputDecoration(labelText: l10n.allGroups),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l10n.allGroups)),
                    ...groups.map((g) =>
                        DropdownMenuItem(value: g.id, child: Text(g.name))),
                  ],
                  onChanged: (v) => setState(() => _selectedGroupId = v),
                ),
              ),
              if (_isMonthView)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: CalendarDatePicker(
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                      onDateChanged: (_) {},
                    ),
                  ),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(child: Text(l10n.dashboardEmptyTitle))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final g = filtered[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: const Icon(
                                Icons.event_available_rounded,
                                color: AppColors.primary,
                              ),
                              title: Text(g.name),
                              subtitle: Text(
                                '${DateFormat.yMMMd(locale).format(g.startDate)} • ${CurrencyFormatter.formatMinor(g.contributionAmountMinor, locale: locale)}',
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
