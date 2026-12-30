import 'pos_printer_service.dart';

Future<List<PosDetectedPrinter>> detectLocalPrintersImpl() async {
  return const [
    PosDetectedPrinter(
      id: 'local-default',
      name: 'Local Device Printer (Auto)',
      transport: 'System Print Spooler',
    ),
  ];
}

Future<PosDetectedPrinter?> pairHardwarePrinterImpl() async => null;

Future<PosPrintResult> printBillsImpl(
  PosPrintBillData bill, {
  required bool includeKot,
  required bool includeCustomerBill,
}) async {
  final label = includeKot && includeCustomerBill
      ? '2 separate bills (KOT + Customer Bill)'
      : (includeKot ? 'KOT' : 'Customer Bill');
  return PosPrintResult(
    success: true,
    printerName: 'Local Device Printer (Auto)',
    message: 'Queued $label for ${bill.paperSize} local printer.',
  );
}
