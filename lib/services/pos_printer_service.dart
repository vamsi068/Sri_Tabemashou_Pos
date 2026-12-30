import 'pos_printer_stub.dart'
    if (dart.library.js_interop) 'pos_printer_web.dart' as impl;

class PosPrintLineItem {
  const PosPrintLineItem({
    required this.name,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String name;
  final int qty;
  final double unitPrice;
  final double lineTotal;
}

class PosPrintBillData {
  const PosPrintBillData({
    required this.brandName,
    required this.address,
    required this.phone,
    required this.gstin,
    required this.receiptHeader,
    required this.paperSize,
    required this.copies,
    required this.orderNumber,
    required this.orderType,
    required this.tableLabel,
    required this.guestCount,
    required this.customerName,
    required this.customerPhone,
    required this.notes,
    required this.paymentMethod,
    required this.isPaid,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.serviceCharge,
    required this.packagingFee,
    required this.taxAmount,
    required this.discountAmount,
    required this.grandTotal,
    this.cashierName = 'Admin',
    this.gstRate = 5.0,
    this.serviceChargeRate = 0.0,
  });

  final String brandName;
  final String address;
  final String phone;
  final String gstin;
  final String receiptHeader;
  final String paperSize;
  final int copies;
  final String orderNumber;
  final String orderType;
  final String tableLabel;
  final int guestCount;
  final String customerName;
  final String customerPhone;
  final String notes;
  final String paymentMethod;
  final bool isPaid;
  final DateTime createdAt;
  final List<PosPrintLineItem> items;
  final double subtotal;
  final double serviceCharge;
  final double packagingFee;
  final double taxAmount;
  final double discountAmount;
  final double grandTotal;
  final String cashierName;
  final double gstRate;
  final double serviceChargeRate;
}

class PosDetectedPrinter {
  const PosDetectedPrinter({
    required this.id,
    required this.name,
    required this.transport,
    this.isHardwareDirect = false,
  });

  final String id;
  final String name;
  final String transport;
  final bool isHardwareDirect;
}

class PosPrintResult {
  const PosPrintResult({
    required this.success,
    required this.printerName,
    required this.message,
  });

  final bool success;
  final String printerName;
  final String message;
}

abstract final class PosPrinterService {
  static Future<List<PosDetectedPrinter>> detectLocalPrinters() =>
      impl.detectLocalPrintersImpl();

  static Future<PosDetectedPrinter?> pairHardwarePrinter() =>
      impl.pairHardwarePrinterImpl();

  /// Prints 2 separate bills:
  /// 1) Kitchen Order Ticket (KOT)
  /// 2) Customer Bill Copy
  static Future<PosPrintResult> printKotAndCustomerBill(
    PosPrintBillData bill,
  ) =>
      impl.printBillsImpl(bill, includeKot: true, includeCustomerBill: true);

  /// Prints only the Customer Bill Copy.
  static Future<PosPrintResult> printCustomerBillOnly(PosPrintBillData bill) =>
      impl.printBillsImpl(bill, includeKot: false, includeCustomerBill: true);

  /// Prints only the Kitchen Order Ticket (KOT).
  static Future<PosPrintResult> printKotOnly(PosPrintBillData bill) =>
      impl.printBillsImpl(bill, includeKot: true, includeCustomerBill: false);
}
