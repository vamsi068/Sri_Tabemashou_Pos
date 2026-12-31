import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'pos_printer_service.dart';

JSObject? _pairedUsbDevice;
JSObject? _pairedSerialPort;
String? _pairedHardwareName;

Future<List<PosDetectedPrinter>> detectLocalPrintersImpl() async {
  final found = <PosDetectedPrinter>[];

  // 1. Auto-detect already-permitted local USB thermal printers (WebUSB)
  try {
    final nav = web.window.navigator as JSObject;
    if (nav.hasProperty('usb'.toJS).toDart) {
      final usb = nav.getProperty('usb'.toJS) as JSObject?;
      if (usb != null && usb.hasProperty('getDevices'.toJS).toDart) {
        final promise = usb.callMethod<JSPromise<JSArray<JSAny?>>>('getDevices'.toJS);
        final devices = (await promise.toDart).toDart;
        for (var i = 0; i < devices.length; i++) {
          final dev = devices[i] as JSObject?;
          if (dev == null) continue;
          final product =
              (dev.getProperty('productName'.toJS) as JSString?)?.toDart ?? '';
          final mfg =
              (dev.getProperty('manufacturerName'.toJS) as JSString?)?.toDart ??
                  '';
          final name = [mfg, product].where((s) => s.trim().isNotEmpty).join(' ');
          final display = name.isEmpty ? 'USB Thermal Printer #${i + 1}' : name;
          _pairedUsbDevice ??= dev;
          _pairedHardwareName ??= display;
          found.add(PosDetectedPrinter(
            id: 'usb-$i',
            name: display,
            transport: 'Local USB (ESC/POS)',
            isHardwareDirect: true,
          ));
        }
      }
    }
  } catch (_) {}

  // 2. Auto-detect already-permitted Serial / Bluetooth SPP printers (Web Serial)
  try {
    final nav = web.window.navigator as JSObject;
    if (nav.hasProperty('serial'.toJS).toDart) {
      final serial = nav.getProperty('serial'.toJS) as JSObject?;
      if (serial != null && serial.hasProperty('getPorts'.toJS).toDart) {
        final promise = serial.callMethod<JSPromise<JSArray<JSAny?>>>('getPorts'.toJS);
        final ports = (await promise.toDart).toDart;
        for (var i = 0; i < ports.length; i++) {
          final port = ports[i] as JSObject?;
          if (port == null) continue;
          _pairedSerialPort ??= port;
          _pairedHardwareName ??= 'Local Serial Thermal Printer #${i + 1}';
          found.add(PosDetectedPrinter(
            id: 'serial-$i',
            name: 'Serial Thermal Printer #${i + 1}',
            transport: 'Local Serial / COM (ESC/POS)',
            isHardwareDirect: true,
          ));
        }
      }
    }
  } catch (_) {}

  // 3. Always include the local device's OS default printer (auto-detected)
  found.add(const PosDetectedPrinter(
    id: 'local-system-printer',
    name: 'Local Device Printer (Auto-Detect)',
    transport: 'OS Default Thermal / System Printer',
    isHardwareDirect: false,
  ));

  return found;
}

Future<PosDetectedPrinter?> pairHardwarePrinterImpl() async {
  final nav = web.window.navigator as JSObject;

  // Try WebUSB first (Epson, Star, Xprinter, TVSE, Rugtek, Retsol, generic class 7 printer)
  try {
    if (nav.hasProperty('usb'.toJS).toDart) {
      final usb = nav.getProperty('usb'.toJS) as JSObject?;
      if (usb != null && usb.hasProperty('requestDevice'.toJS).toDart) {
        final filter = JSObject()..setProperty('classCode'.toJS, 7.toJS);
        final opts = JSObject()
          ..setProperty('filters'.toJS, <JSAny>[filter].toJS);
        final dev = await usb
            .callMethod<JSPromise<JSObject>>('requestDevice'.toJS, opts)
            .toDart;
        final product =
            (dev.getProperty('productName'.toJS) as JSString?)?.toDart ?? '';
        final mfg =
            (dev.getProperty('manufacturerName'.toJS) as JSString?)?.toDart ??
                '';
        final label = [mfg, product].where((s) => s.trim().isNotEmpty).join(' ');
        final name = label.isEmpty ? 'USB Thermal Printer' : label;
        _pairedUsbDevice = dev;
        _pairedHardwareName = name;
        return PosDetectedPrinter(
          id: 'usb-paired',
          name: name,
          transport: 'Local USB (ESC/POS)',
          isHardwareDirect: true,
        );
      }
    }
  } catch (_) {}

  // Fallback to Web Serial (Bluetooth SPP / USB-to-Serial COM thermal printers)
  try {
    if (nav.hasProperty('serial'.toJS).toDart) {
      final serial = nav.getProperty('serial'.toJS) as JSObject?;
      if (serial != null && serial.hasProperty('requestPort'.toJS).toDart) {
        final port = await serial
            .callMethod<JSPromise<JSObject>>('requestPort'.toJS)
            .toDart;
        _pairedSerialPort = port;
        _pairedHardwareName = 'Serial Thermal Printer';
        return const PosDetectedPrinter(
          id: 'serial-paired',
          name: 'Serial Thermal Printer',
          transport: 'Local Serial / COM (ESC/POS)',
          isHardwareDirect: true,
        );
      }
    }
  } catch (_) {}

  return null;
}

Future<PosPrintResult> printBillsImpl(
  PosPrintBillData bill, {
  required bool includeKot,
  required bool includeCustomerBill,
}) async {
  // Ensure we checked for any already-connected local USB/Serial printers
  if (_pairedUsbDevice == null && _pairedSerialPort == null) {
    await detectLocalPrintersImpl();
  }

  // 1. Direct raw ESC/POS hardware print (auto-cuts 2 separate slips)
  if (_pairedUsbDevice != null) {
    try {
      final raw = _buildEscPosBytes(
        bill,
        includeKot: includeKot,
        includeCustomerBill: includeCustomerBill,
      );
      await _writeToUsbPrinter(_pairedUsbDevice!, raw);
      final name = _pairedHardwareName ?? 'USB Thermal Printer';
      return PosPrintResult(
        success: true,
        printerName: name,
        message: includeKot && includeCustomerBill
            ? 'Printed 2 separate bills (1. KOT + 2. Customer Bill) on $name.'
            : 'Printed on $name.',
      );
    } catch (_) {
      // Fall through cleanly to local OS print spooler
    }
  }

  if (_pairedSerialPort != null) {
    try {
      final raw = _buildEscPosBytes(
        bill,
        includeKot: includeKot,
        includeCustomerBill: includeCustomerBill,
      );
      await _writeToSerialPrinter(_pairedSerialPort!, raw);
      final name = _pairedHardwareName ?? 'Serial Thermal Printer';
      return PosPrintResult(
        success: true,
        printerName: name,
        message: includeKot && includeCustomerBill
            ? 'Printed 2 separate bills (1. KOT + 2. Customer Bill) on $name.'
            : 'Printed on $name.',
      );
    } catch (_) {
      // Fall through cleanly to local OS print spooler
    }
  }

  // 2. Local Device Default Printer (e.g., Windows POS-80 thermal driver):
  // Print 1st KOT (separate sheet -> auto-cut) and then 2nd Customer Bill (separate sheet -> auto-cut)
  // with NO tear-here mark and NO blank roll waste!
  // (With Chrome --kiosk-printing or paired USB ESC/POS, both separate cut bills print silently in 1 click.)
  if (includeKot) {
    final kotHtml = _buildThermalHtml(
      bill,
      includeKot: true,
      includeCustomerBill: false,
    );
    await _printSingleSheetViaIframe(kotHtml);
  }

  if (includeCustomerBill) {
    if (includeKot) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    for (var copy = 0; copy < bill.copies.clamp(1, 3); copy++) {
      if (copy > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      final custHtml = _buildThermalHtml(
        bill,
        includeKot: false,
        includeCustomerBill: true,
      );
      await _printSingleSheetViaIframe(custHtml);
    }
  }

  final desc = includeKot && includeCustomerBill
      ? '2 separate auto-cut bills (1. KOT, 2. Customer Bill)'
      : (includeKot ? 'Kitchen Order Ticket (KOT)' : 'Customer Bill Copy');
  return PosPrintResult(
    success: true,
    printerName: 'Local Device Printer (Auto)',
    message: 'Sent $desc (${bill.paperSize}) to local device printer.',
  );
}

Future<void> _writeToUsbPrinter(JSObject device, Uint8List bytes) async {
  await device.callMethod<JSPromise<JSAny?>>('open'.toJS).toDart;
  final cfg = device.getProperty('configuration'.toJS);
  if (cfg == null || cfg.isUndefinedOrNull) {
    await device
        .callMethod<JSPromise<JSAny?>>('selectConfiguration'.toJS, 1.toJS)
        .toDart;
  }
  await device
      .callMethod<JSPromise<JSAny?>>('claimInterface'.toJS, 0.toJS)
      .toDart;
  // Standard USB printer bulk OUT endpoint is usually 1 (fallback 2)
  try {
    await device
        .callMethod<JSPromise<JSAny?>>(
          'transferOut'.toJS,
          1.toJS,
          bytes.toJS,
        )
        .toDart;
  } catch (_) {
    await device
        .callMethod<JSPromise<JSAny?>>(
          'transferOut'.toJS,
          2.toJS,
          bytes.toJS,
        )
        .toDart;
  }
}

Future<void> _writeToSerialPrinter(JSObject port, Uint8List bytes) async {
  try {
    final openOpts = JSObject()..setProperty('baudRate'.toJS, 9600.toJS);
    await port.callMethod<JSPromise<JSAny?>>('open'.toJS, openOpts).toDart;
  } catch (_) {
    // Already open
  }
  final writable = port.getProperty('writable'.toJS) as JSObject?;
  if (writable == null) throw StateError('Serial port not writable');
  final writer = writable.callMethod<JSObject>('getWriter'.toJS);
  try {
    await writer
        .callMethod<JSPromise<JSAny?>>('write'.toJS, bytes.toJS)
        .toDart;
  } finally {
    writer.callMethod<JSAny?>('releaseLock'.toJS);
  }
}

Future<void> _printSingleSheetViaIframe(String html) async {
  final iframe = web.document.createElement('iframe') as web.HTMLIFrameElement;
  iframe.style.position = 'fixed';
  iframe.style.right = '0';
  iframe.style.bottom = '0';
  iframe.style.width = '0';
  iframe.style.height = '0';
  iframe.style.border = '0';
  web.document.body?.append(iframe);

  final doc = iframe.contentDocument;
  final win = iframe.contentWindow;
  if (doc != null && win != null) {
    final jsDoc = doc as JSObject;
    jsDoc.callMethod<JSAny?>('open'.toJS);
    jsDoc.callMethod<JSAny?>('write'.toJS, html.toJS);
    jsDoc.callMethod<JSAny?>('close'.toJS);

    await Future<void>.delayed(const Duration(milliseconds: 220));

    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    final onAfterPrint = ((web.Event _) => finish()).toJS;
    win.addEventListener('afterprint', onAfterPrint);

    win.focus();
    win.print();

    // Wait for the print dialog to close (`afterprint`), with a generous fallback
    await done.future.timeout(
      const Duration(seconds: 25),
      onTimeout: () {},
    );
    win.removeEventListener('afterprint', onAfterPrint);
  }

  Future<void>.delayed(const Duration(milliseconds: 500), () {
    iframe.remove();
  });
}

String _fmtDateShort(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final mo = dt.month.toString().padLeft(2, '0');
  final yy = (dt.year % 100).toString().padLeft(2, '0');
  return '$d/$mo/$yy';
}

String _fmtTime24(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final mi = dt.minute.toString().padLeft(2, '0');
  return '$h:$mi';
}

String _fmtDateTime(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final mo = dt.month.toString().padLeft(2, '0');
  final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
  final mi = dt.minute.toString().padLeft(2, '0');
  final ap = dt.hour >= 12 ? 'PM' : 'AM';
  return '$d/$mo/${dt.year} $h:$mi $ap';
}

String _cleanTableLabel(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  if (t.toUpperCase().startsWith('T')) return t.toUpperCase();
  return 'T$t';
}

String _tokenFromOrder(String orderNum) {
  final digits = orderNum.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return orderNum;
  return digits.length > 3 ? digits.substring(digits.length - 3) : digits;
}

String _escHtml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _buildThermalHtml(
  PosPrintBillData b, {
  required bool includeKot,
  required bool includeCustomerBill,
}) {
  final is58 = b.paperSize == '58mm';
  // Keep printable width safely inside the thermal printhead (70mm on 80mm roll / 48mm on 58mm roll)
  // so numbers on the right NEVER get clipped!
  final contentMm = is58 ? '48mm' : '70mm';
  final baseFontPx = is58 ? '10.5px' : '12px';
  final dtStr = _fmtDateTime(b.createdAt);
  final dateShort = _fmtDateShort(b.createdAt);
  final time24 = _fmtTime24(b.createdAt);
  final cleanTbl = _cleanTableLabel(b.tableLabel);
  final kotTableLine = b.orderType == 'Dine-In' && cleanTbl.isNotEmpty
      ? 'Table: $cleanTbl (${b.guestCount} Guests)'
      : 'Type: ${_escHtml(b.orderType)}';
  final rightTypeLine = b.orderType == 'Dine-In' && cleanTbl.isNotEmpty
      ? 'Dine In: $cleanTbl'
      : _escHtml(b.orderType);
  final tokenNo = _tokenFromOrder(b.orderNumber);
  final totalQty = b.items.fold<int>(0, (s, i) => s + i.qty);

  // Round-off to nearest whole rupee (just like Cafe Ice Magic receipt)
  final roundedTotal = b.grandTotal.roundToDouble();
  final roundOff = roundedTotal - b.grandTotal;
  final halfGstRate = b.gstRate > 0 ? b.gstRate / 2.0 : 2.5;
  final halfGstLabel = halfGstRate == halfGstRate.roundToDouble()
      ? halfGstRate.toStringAsFixed(0)
      : halfGstRate.toStringAsFixed(1);
  final cgst = b.taxAmount / 2.0;
  final sgst = b.taxAmount - cgst;

  final buf = StringBuffer('''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <title>${_escHtml(b.brandName)} — ${_escHtml(b.orderNumber)}</title>
  <style>
    /* Clean single-roll printing with zero blank paper waste on POS-80 */
    @page {
      margin: 0;
    }
    * {
      box-sizing: border-box;
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }
    html, body {
      margin: 0;
      padding: 0;
      width: $contentMm;
      height: auto !important;
      /* Cafe Ice Magic clean regular sans-serif — crisp & legible on 203-DPI thermal printers without ink bleed */
      font-family: Verdana, 'Segoe UI', Tahoma, Arial, Helvetica, sans-serif;
      color: #000000;
      background: #ffffff;
      font-size: $baseFontPx;
      font-weight: 400;
      letter-spacing: 0.2px;
      line-height: 1.4;
      -webkit-font-smoothing: antialiased;
    }
    .bill-copy {
      width: $contentMm;
      margin: 0;
      padding: 2mm 1.5mm 3mm;
    }
    .center { text-align: center; }
    .semi { font-weight: 600; }
    .brand-title {
      font-size: ${is58 ? '13px' : '14.5px'};
      font-weight: 600;
      letter-spacing: 0.3px;
      margin: 1px 0 3px;
    }
    .addr {
      font-size: ${is58 ? '9.5px' : '11px'};
      font-weight: 400;
      line-height: 1.38;
      margin: 1px 0;
    }
    .line-solid {
      border-top: 1.2px solid #000000;
      margin: 5px 0;
    }
    /* Present KOT boxed header with lighter, cleaner Cafe Ice Magic font */
    .kot-banner {
      border: 1.5px solid #000000;
      padding: 4px;
      font-size: ${is58 ? '11.5px' : '13px'};
      font-weight: 600;
      text-align: center;
      letter-spacing: 0.4px;
      margin-bottom: 5px;
    }
    .kot-meta {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 400;
      line-height: 1.45;
    }
    .kot-item td {
      font-size: ${is58 ? '11px' : '12.5px'};
      font-weight: 600;
      padding: 3.5px 0;
    }
    .note-box {
      border: 1px solid #000000;
      padding: 4px 6px;
      margin-top: 5px;
      font-size: 10.5px;
      font-weight: 400;
    }
    /* Cafe Ice Magic Customer Bill tables */
    table {
      width: 100%;
      border-collapse: collapse;
      table-layout: fixed;
    }
    th, td {
      padding: 2.5px 1px;
      vertical-align: top;
      color: #000000;
      word-wrap: break-word;
    }
    .r { text-align: right; white-space: nowrap; }
    .c { text-align: center; white-space: nowrap; }
    .meta-tbl td {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 400;
      padding: 1.5px 0;
      line-height: 1.38;
    }
    .items-tbl th {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 600;
      padding: 3px 1px;
      border-bottom: 1.2px solid #000000;
    }
    .items-tbl td {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 400;
      padding: 4px 1px;
    }
    .sum-tbl td {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 400;
      padding: 2px 1px;
    }
    .grand-row td {
      font-size: ${is58 ? '13px' : '14.5px'};
      font-weight: 600;
      padding: 5px 1px 2px;
    }
    .footer-txt {
      font-size: ${is58 ? '10px' : '11px'};
      font-weight: 400;
      margin-top: 3px;
    }
  </style>
</head>
<body>
''');

  // BILL 1: KOT (1st in single-press print, clean regular/semi-bold Cafe Ice Magic font)
  if (includeKot) {
    buf.writeln('<section class="bill-copy kot-copy">');
    buf.writeln('<div class="kot-banner">KITCHEN ORDER TICKET (KOT)</div>');
    buf.writeln(
        '<div class="center semi" style="font-size:12px;">${_escHtml(b.brandName.toUpperCase())}</div>');
    buf.writeln('<div class="line-solid"></div>');
    buf.writeln('<div class="kot-meta">');
    buf.writeln(
        '<div>Order: <span class="semi">${_escHtml(b.orderNumber)}</span> &nbsp;|&nbsp; Token: <span class="semi">$tokenNo</span></div>');
    buf.writeln('<div>Time: $dtStr</div>');
    buf.writeln('<div class="semi">$kotTableLine</div>');
    if (b.customerName.trim().isNotEmpty) {
      buf.writeln('<div>Guest: ${_escHtml(b.customerName)}</div>');
    }
    buf.writeln('</div>');
    buf.writeln('<div class="line-solid"></div>');
    buf.writeln(
        '<table><thead><tr><th align="left" style="width:20%;font-weight:600;">QTY</th><th align="left" style="width:80%;font-weight:600;">DISH / ITEM</th></tr></thead><tbody>');
    for (final item in b.items) {
      buf.writeln(
          '<tr class="kot-item"><td>${item.qty} x</td><td>${_escHtml(item.name)}</td></tr>');
    }
    buf.writeln('</tbody></table>');
    if (b.notes.trim().isNotEmpty) {
      buf.writeln('<div class="note-box">NOTE: ${_escHtml(b.notes)}</div>');
    }
    buf.writeln('<div class="line-solid"></div>');
    buf.writeln(
        '<div class="center" style="font-size:10px;font-weight:400;">*** BILL 1 OF 2 — KITCHEN COPY ***</div>');
    buf.writeln('</section>');
  }

  // BILL 2: CUSTOMER BILL COPY (No logo, clean Cafe Ice Magic layout & lighter crisp font!)
  if (includeCustomerBill) {
    buf.writeln('<section class="bill-copy cust-copy">');
    buf.writeln('<div class="center brand-title">${_escHtml(b.brandName)}</div>');
    if (b.address.trim().isNotEmpty) {
      buf.writeln('<div class="center addr">${_escHtml(b.address)}</div>');
    }
    if (b.phone.trim().isNotEmpty) {
      buf.writeln('<div class="center addr">Ph: ${_escHtml(b.phone)}</div>');
    }
    if (b.gstin.trim().isNotEmpty) {
      buf.writeln(
          '<div class="center addr">GSTIN : ${_escHtml(b.gstin)}</div>');
    }
    buf.writeln('<div class="line-solid"></div>');

    // Guest Name & Phone line
    if (b.customerName.trim().isNotEmpty || b.customerPhone.trim().isNotEmpty) {
      final guestDisplay = b.customerName.trim().isNotEmpty
          ? _escHtml(b.customerName)
          : 'Walk-in Guest';
      final phonePart = b.customerPhone.trim().isNotEmpty
          ? ' (M: ${_escHtml(b.customerPhone)})'
          : '';
      buf.writeln(
          '<div style="font-size:${is58 ? '10px' : '11px'};font-weight:400;">Name: $guestDisplay$phonePart</div>');
      buf.writeln('<div class="line-solid"></div>');
    }

    // 2-Column Metadata Grid (Date / Cashier / Token No.  |  Dine In / Bill No. / Persons)
    buf.writeln('<table class="meta-tbl"><tbody>');
    buf.writeln(
        '<tr><td style="width:52%;">Date: $dateShort<br>$time24</td><td style="width:48%;"><span class="semi">$rightTypeLine</span></td></tr>');
    buf.writeln(
        '<tr><td>Cashier: ${_escHtml(b.cashierName)}</td><td>Bill No.: ${_escHtml(b.orderNumber)}</td></tr>');
    buf.writeln(
        '<tr><td class="semi">Token No.: $tokenNo</td><td>${b.orderType == 'Dine-In' ? 'Persons: ${b.guestCount}' : 'Pay: ${_escHtml(b.paymentMethod)}'}</td></tr>');
    buf.writeln('</tbody></table>');
    buf.writeln('<div class="line-solid"></div>');

    // 4-Column Itemized Table: Item | Qty. | Price | Amount
    buf.writeln('<table class="items-tbl">');
    buf.writeln(
        '<thead><tr><th align="left" style="width:44%;">Item</th><th class="c" style="width:12%;">Qty.</th><th class="r" style="width:21%;">Price</th><th class="r" style="width:23%;">Amount</th></tr></thead>');
    buf.writeln('<tbody>');
    for (final item in b.items) {
      buf.writeln(
          '<tr><td>${_escHtml(item.name)}</td><td class="c">${item.qty}</td><td class="r">${item.unitPrice.toStringAsFixed(2)}</td><td class="r">${item.lineTotal.toStringAsFixed(2)}</td></tr>');
    }
    buf.writeln('</tbody></table>');
    buf.writeln('<div class="line-solid"></div>');

    // Summary & Split Tax Block
    buf.writeln('<table class="sum-tbl"><tbody>');
    buf.writeln(
        '<tr><td style="width:46%;">Total Qty: $totalQty</td><td style="width:26%;" class="r">Sub Total</td><td style="width:28%;" class="r">${b.subtotal.toStringAsFixed(2)}</td></tr>');
    if (b.serviceCharge > 0) {
      final scLabel = b.serviceChargeRate > 0
          ? 'Service@${b.serviceChargeRate.toStringAsFixed(0)}%'
          : 'Service Charge';
      buf.writeln(
          '<tr><td colspan="2" class="r">$scLabel</td><td class="r">${b.serviceCharge.toStringAsFixed(2)}</td></tr>');
    }
    if (b.packagingFee > 0) {
      buf.writeln(
          '<tr><td colspan="2" class="r">Packaging</td><td class="r">${b.packagingFee.toStringAsFixed(2)}</td></tr>');
    }
    if (b.discountAmount > 0) {
      buf.writeln(
          '<tr><td colspan="2" class="r">Discount</td><td class="r">-${b.discountAmount.toStringAsFixed(2)}</td></tr>');
    }
    if (b.taxAmount > 0) {
      buf.writeln(
          '<tr><td class="r">CGST@$halfGstLabel%</td><td class="r">$halfGstLabel%</td><td class="r">${cgst.toStringAsFixed(2)}</td></tr>');
      buf.writeln(
          '<tr><td class="r">SGST@$halfGstLabel%</td><td class="r">$halfGstLabel%</td><td class="r">${sgst.toStringAsFixed(2)}</td></tr>');
    }
    buf.writeln('</tbody></table>');
    buf.writeln('<div class="line-solid"></div>');

    // Round off + Grand Total
    buf.writeln('<table class="sum-tbl"><tbody>');
    if (roundOff.abs() >= 0.005) {
      final sign = roundOff >= 0 ? '+' : '';
      buf.writeln(
          '<tr><td style="width:58%;" class="r">Round off</td><td style="width:42%;" class="r">$sign${roundOff.toStringAsFixed(2)}</td></tr>');
    }
    buf.writeln(
        '<tr class="grand-row"><td class="r">Grand Total</td><td class="r">₹ ${roundedTotal.toStringAsFixed(2)}</td></tr>');
    buf.writeln('</tbody></table>');
    buf.writeln('<div class="line-solid"></div>');

    // Clean Footer: Payment + ONLY "Thank You Please Visit Again"
    buf.writeln(
        '<div class="center footer-txt">Payment: ${_escHtml(b.paymentMethod)} • ${b.isPaid ? 'PAID' : 'UNPAID'}</div>');
    buf.writeln(
        '<div class="center footer-txt">Thank You Please Visit Again</div>');
    buf.writeln('</section>');
  }

  buf.writeln('</body></html>');
  return buf.toString();
}

Uint8List _buildEscPosBytes(
  PosPrintBillData b, {
  required bool includeKot,
  required bool includeCustomerBill,
}) {
  final out = <int>[];
  void addCmd(List<int> cmd) => out.addAll(cmd);
  void addLine(String text) => out.addAll(utf8.encode('$text\n'));
  final cols = b.paperSize == '58mm' ? 32 : 42;
  final sep = '-' * cols;
  final dtStr = _fmtDateTime(b.createdAt);

  void cutPaper() {
    addLine('');
    addLine('');
    addLine('');
    addCmd([0x1D, 0x56, 0x42, 0x00]); // GS V 66 0 (partial cut)
  }

  // Slip 1: KOT
  if (includeKot) {
    addCmd([0x1B, 0x40]); // ESC @ init
    addCmd([0x1B, 0x61, 0x01]); // center
    addCmd([0x1B, 0x45, 0x01]); // bold on
    addLine('*** KITCHEN ORDER TICKET ***');
    addLine(b.brandName.toUpperCase());
    addCmd([0x1B, 0x45, 0x00]); // bold off
    addCmd([0x1B, 0x61, 0x00]); // left
    addLine(sep);
    addLine('Order : ${b.orderNumber}');
    addLine('Time  : $dtStr');
    addLine(b.orderType == 'Dine-In' && b.tableLabel.isNotEmpty
        ? 'Table : ${_cleanTableLabel(b.tableLabel)} (${b.guestCount} Guests)'
        : 'Type  : ${b.orderType}');
    addLine(sep);
    addCmd([0x1B, 0x45, 0x01]);
    for (final item in b.items) {
      addLine('${item.qty} x  ${item.name}');
    }
    addCmd([0x1B, 0x45, 0x00]);
    if (b.notes.trim().isNotEmpty) {
      addLine(sep);
      addLine('NOTE: ${b.notes}');
    }
    addLine(sep);
    addCmd([0x1B, 0x61, 0x01]);
    addLine('KITCHEN COPY (1 OF 2)');
    cutPaper();
  }

  // Slip 2: Customer Bill
  if (includeCustomerBill) {
    for (var copy = 0; copy < b.copies.clamp(1, 3); copy++) {
      addCmd([0x1B, 0x40]);
      addCmd([0x1B, 0x61, 0x01]);
      addCmd([0x1B, 0x45, 0x01]);
      addLine(b.brandName.toUpperCase());
      addCmd([0x1B, 0x45, 0x00]);
      if (b.address.trim().isNotEmpty) addLine(b.address);
      if (b.phone.trim().isNotEmpty) addLine('Tel: ${b.phone}');
      if (b.gstin.trim().isNotEmpty) addLine('GSTIN: ${b.gstin}');
      addLine('CUSTOMER BILL COPY');
      addCmd([0x1B, 0x61, 0x00]);
      addLine(sep);
      addLine('Bill  : ${b.orderNumber}');
      addLine('Date  : $dtStr');
      if (b.customerName.trim().isNotEmpty) addLine('Guest : ${b.customerName}');
      addLine(sep);
      for (final item in b.items) {
        final left = '${item.qty}x ${item.name}';
        final right = 'Rs.${item.lineTotal.toStringAsFixed(2)}';
        final pad = (cols - left.length - right.length).clamp(1, cols);
        addLine('$left${' ' * pad}$right');
      }
      addLine(sep);
      addLine('Subtotal       : Rs.${b.subtotal.toStringAsFixed(2)}');
      if (b.serviceCharge > 0) {
        addLine('Service Charge : Rs.${b.serviceCharge.toStringAsFixed(2)}');
      }
      if (b.taxAmount > 0) {
        addLine('GST            : Rs.${b.taxAmount.toStringAsFixed(2)}');
      }
      addCmd([0x1B, 0x45, 0x01]);
      addLine('TOTAL          : Rs.${b.grandTotal.toStringAsFixed(2)}');
      addCmd([0x1B, 0x45, 0x00]);
      addLine(sep);
      addCmd([0x1B, 0x61, 0x01]);
      addLine('Paid via ${b.paymentMethod} (${b.isPaid ? 'PAID' : 'UNPAID'})');
      addLine('Thank You Please Visit Again');
      cutPaper();
    }
  }

  return Uint8List.fromList(out);
}
