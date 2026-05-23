import 'dart:io';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/models/transaction.dart';
import 'package:flux/app/core/services/settings_service.dart';

class DateRange {
  final DateTime start;
  final DateTime end;
  final String label;

  const DateRange({
    required this.start,
    required this.end,
    this.label = 'Custom',
  });
}

class ExportService extends GetxService {
  Future<File> exportAsPdf(List<Transaction> transactions, DateRange range) async {
    final pdf = pw.Document();
    
    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          _buildHeader(range),
          pw.SizedBox(height: 20),
          _buildSummaryRow(transactions),
          pw.SizedBox(height: 20),
          _buildTable(transactions),
        ],
      ),
    );
    
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/flux_export_${range.label.replaceAll(' ', '_')}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<File> exportAsXlsx(List<Transaction> transactions, DateRange range) async {
    final excel = Excel.createExcel();
    final sheet = excel['Transactions'];

    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Description'),
      TextCellValue('Category'),
      TextCellValue('Type'),
      TextCellValue('Amount'),
    ]);

    for (final tx in transactions) {
      sheet.appendRow([
        TextCellValue(DateFormat('dd/MM/yyyy').format(tx.date)),
        TextCellValue(tx.description),
        TextCellValue(tx.category),
        TextCellValue(tx.type.name),
        TextCellValue(tx.amount.toString()),
      ]);
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/flux_export_${range.label.replaceAll(' ', '_')}.xlsx');
    await file.writeAsBytes(excel.encode()!);
    return file;
  }

  Future<void> shareFile(File file) async {
    await Share.shareXFiles([XFile(file.path)]);
  }

  pw.Widget _buildHeader(DateRange range) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Flux Transactions Export', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text('Period: ${DateFormat('dd MMM yyyy').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}'),
      ],
    );
  }

  pw.Widget _buildSummaryRow(List<Transaction> transactions) {
    // Basic summary implementation
    return pw.Text('Total Transactions: ${transactions.length}');
  }

  pw.Widget _buildTable(List<Transaction> transactions) {
    return pw.TableHelper.fromTextArray(
      headers: ['Date', 'Description', 'Category', 'Type', 'Amount'],
      data: transactions.map((tx) => [
        DateFormat('dd/MM/yyyy').format(tx.date),
        tx.description,
        tx.category,
        tx.type.name,
        '${Get.find<SettingsService>().symbol}${tx.amount.toStringAsFixed(2)}',
      ]).toList(),
    );
  }
}
