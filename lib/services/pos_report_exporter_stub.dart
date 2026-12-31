import 'pos_report_exporter.dart';

Future<String> exportExcelCsvImpl(PosReportExportData data) async {
  return 'Prepared Excel CSV (${data.orders.length} orders) for ${data.periodLabel}.';
}

Future<String> exportPdfReportImpl(PosReportExportData data) async {
  return 'Prepared PDF Report (${data.orders.length} orders) for ${data.periodLabel}.';
}
