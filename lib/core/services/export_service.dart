import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../features/daret/data/daret_repository.dart';
import '../utils/currency_formatter.dart';

/// Generates PDF and CSV reports for Daret Premium users.
abstract final class ExportService {
  static Future<void> exportGroupCsv(GroupBundle bundle) async {
    final rows = <List<dynamic>>[
      ['Participant', 'Due Date', 'Expected (Minor)', 'Paid (Minor)', 'Status'],
      ...bundle.contributions.map((c) {
        final p = bundle.participants.firstWhere(
          (x) => x.id == c.participantId,
          orElse: () => bundle.participants.first,
        );
        return [
          p.displayName,
          c.dueDate.toIso8601String().split('T').first,
          c.expectedAmountMinor,
          c.paidAmountMinor,
          c.status.name,
        ];
      }),
    ];

    final csvData = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/daret_${bundle.group.id}.csv');
    await file.writeAsString(csvData);
    await Share.shareXFiles([XFile(file.path)], text: bundle.group.name);
  }

  static Future<void> exportGroupPdf(
    GroupBundle bundle, {
    required String locale,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Daret Report: ${bundle.group.name}',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Participants: ${bundle.group.participantCount} | Payout/Cycle: ${CurrencyFormatter.formatMinor(bundle.group.totalPayoutPerCycleMinor, currencyCode: bundle.group.currencyCode, locale: locale)}',
            ),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Participant', 'Expected', 'Paid', 'Status'],
              data: bundle.contributions.map((c) {
                final p = bundle.participants.firstWhere(
                  (x) => x.id == c.participantId,
                  orElse: () => bundle.participants.first,
                );
                return [
                  p.displayName,
                  CurrencyFormatter.formatMinor(c.expectedAmountMinor,
                      currencyCode: bundle.group.currencyCode, locale: locale),
                  CurrencyFormatter.formatMinor(c.paidAmountMinor,
                      currencyCode: bundle.group.currencyCode, locale: locale),
                  c.status.name,
                ];
              }).toList(),
            ),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/daret_${bundle.group.id}.pdf');
    await file.writeAsBytes(await doc.save());
    await Share.shareXFiles([XFile(file.path)], text: bundle.group.name);
  }
}
