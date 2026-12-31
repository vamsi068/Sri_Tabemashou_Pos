import '../models/pos_models.dart';
import 'pos_report_exporter_stub.dart'
    if (dart.library.js_interop) 'pos_report_exporter_web.dart' as impl;

class PosReportExportData {
  const PosReportExportData({
    required this.brandName,
    required this.periodLabel,
    required this.outletLabel,
    required this.compareLabel,
    required this.grossSales,
    required this.netSales,
    required this.taxCollected,
    required this.serviceCollected,
    required this.orders,
    required this.topItems,
    required this.categoryTotals,
    required this.paymentTotals,
  });

  final String brandName;
  final String periodLabel;
  final String outletLabel;
  final String? compareLabel;
  final double grossSales;
  final double netSales;
  final double taxCollected;
  final double serviceCollected;
  final List<PosOrder> orders;
  final List<MapEntry<String, double>> topItems;
  final List<MapEntry<String, double>> categoryTotals;
  final List<MapEntry<String, double>> paymentTotals;
}

abstract final class PosReportExporter {
  static Future<String> exportExcelCsv(PosReportExportData data) =>
      impl.exportExcelCsvImpl(data);

  static Future<String> exportPdfReport(PosReportExportData data) =>
      impl.exportPdfReportImpl(data);
}
