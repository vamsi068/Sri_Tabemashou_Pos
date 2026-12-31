import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'pos_report_exporter.dart';

String _csvCell(String v) {
  final escaped = v.replaceAll('"', '""');
  return '"$escaped"';
}

String _escHtml(String input) => input
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _fmtDate(DateTime d) {
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  final hh = d.hour.toString().padLeft(2, '0');
  final mn = d.minute.toString().padLeft(2, '0');
  return '$dd/$mm/${d.year} $hh:$mn';
}

Future<String> exportExcelCsvImpl(PosReportExportData data) async {
  final buf = StringBuffer();
  buf.writeln(
      '${_csvCell('${data.brandName} — Sales Report')},${_csvCell(data.periodLabel)},${_csvCell(data.outletLabel)}');
  buf.writeln('');
  buf.writeln('SUMMARY METRIC,VALUE');
  buf.writeln('Gross Sales,${data.grossSales.toStringAsFixed(2)}');
  buf.writeln('Net Sales,${data.netSales.toStringAsFixed(2)}');
  buf.writeln('GST Collected,${data.taxCollected.toStringAsFixed(2)}');
  buf.writeln('Service Charge,${data.serviceCollected.toStringAsFixed(2)}');
  buf.writeln('Total Orders,${data.orders.length}');
  buf.writeln('');
  buf.writeln('PAYMENT METHOD,AMOUNT');
  for (final e in data.paymentTotals) {
    buf.writeln('${_csvCell(e.key)},${e.value.toStringAsFixed(2)}');
  }
  buf.writeln('');
  buf.writeln('CATEGORY,REVENUE');
  for (final e in data.categoryTotals) {
    buf.writeln('${_csvCell(e.key)},${e.value.toStringAsFixed(2)}');
  }
  buf.writeln('');
  buf.writeln(
      'ORDER NO,DATE & TIME,CUSTOMER,PHONE,TYPE,SOURCE,PAYMENT,ITEMS,SUBTOTAL,SERVICE,GST,TOTAL');
  for (final o in data.orders) {
    final itemsStr = o.items.map((i) => '${i.qty}x ${i.name}').join('; ');
    buf.writeln([
      _csvCell(o.orderNumber),
      _csvCell(_fmtDate(o.createdAt)),
      _csvCell(o.customerName),
      _csvCell(o.customerPhone),
      _csvCell(o.orderType),
      _csvCell(o.isWebOrder ? 'Web' : 'Store'),
      _csvCell(o.paymentMethod),
      _csvCell(itemsStr),
      o.subtotalAmount.toStringAsFixed(2),
      o.serviceCharge.toStringAsFixed(2),
      o.taxAmount.toStringAsFixed(2),
      o.totalAmount.toStringAsFixed(2),
    ].join(','));
  }

  // UTF-8 BOM so Microsoft Excel renders ₹ and Unicode cleanly
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(buf.toString())]);
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8;'),
  );
  final url = web.URL.createObjectURL(blob);
  final now = DateTime.now();
  final stamp =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  final fileName = 'Sri_Tabemashou_Report_$stamp.csv';

  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.download = fileName;
  anchor.style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 3),
    () => web.URL.revokeObjectURL(url),
  );

  return 'Downloaded Excel report ($fileName) with ${data.orders.length} order(s).';
}

Future<String> exportPdfReportImpl(PosReportExportData data) async {
  final orderRows = StringBuffer();
  for (final o in data.orders) {
    final itemsStr = o.items.map((i) => '${i.qty}x ${i.name}').join(', ');
    orderRows.writeln('''
<tr>
  <td><strong>${_escHtml(o.orderNumber)}</strong></td>
  <td>${_escHtml(_fmtDate(o.createdAt))}</td>
  <td>${_escHtml(o.customerName)}</td>
  <td>${_escHtml(o.orderType)}</td>
  <td>${_escHtml(itemsStr)}</td>
  <td>${_escHtml(o.paymentMethod)}</td>
  <td class="num">₹${o.totalAmount.toStringAsFixed(2)}</td>
</tr>''');
  }

  final catRows = data.categoryTotals
      .map((e) =>
          '<tr><td>${_escHtml(e.key)}</td><td class="num">₹${e.value.toStringAsFixed(2)}</td></tr>')
      .join();
  final payRows = data.paymentTotals
      .map((e) =>
          '<tr><td>${_escHtml(e.key)}</td><td class="num">₹${e.value.toStringAsFixed(2)}</td></tr>')
      .join();

  final html = '''<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<title>${_escHtml(data.brandName)} — Sales Report (${_escHtml(data.periodLabel)})</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color: #172B2A; margin: 0; font-size: 12px; }
  .head { display: flex; justify-content: space-between; align-items: flex-end; border-bottom: 2px solid #074E4A; padding-bottom: 10px; margin-bottom: 16px; }
  h1 { margin: 0; font-size: 22px; color: #053C39; }
  .sub { color: #5D6D6C; font-size: 11px; margin-top: 3px; }
  .kpis { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; margin-bottom: 16px; }
  .kpi { border: 1px solid #E5DDD0; border-radius: 10px; padding: 10px 12px; background: #FAF7F1; }
  .kpi .lbl { font-size: 10px; color: #6B7B7A; text-transform: uppercase; letter-spacing: 0.6px; }
  .kpi .val { font-size: 18px; font-weight: 700; color: #053C39; margin-top: 4px; }
  .grid2 { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; margin-bottom: 16px; }
  h2 { font-size: 13px; color: #053C39; margin: 0 0 8px 0; text-transform: uppercase; letter-spacing: 0.5px; }
  table { width: 100%; border-collapse: collapse; margin-bottom: 14px; }
  th { background: #074E4A; color: #fff; text-align: left; padding: 7px 8px; font-size: 11px; }
  td { border-bottom: 1px solid #EAE0D2; padding: 6px 8px; font-size: 11px; vertical-align: top; }
  .num { text-align: right; font-variant-numeric: tabular-nums; }
</style>
</head>
<body>
  <div class="head">
    <div>
      <h1>${_escHtml(data.brandName)} — Sales Report</h1>
      <div class="sub">Period: ${_escHtml(data.periodLabel)} • Channel: ${_escHtml(data.outletLabel)}${data.compareLabel != null ? ' • Compared to: ${_escHtml(data.compareLabel!)}' : ''}</div>
    </div>
    <div class="sub">Generated: ${_escHtml(_fmtDate(DateTime.now()))}</div>
  </div>
  <div class="kpis">
    <div class="kpi"><div class="lbl">Gross Sales</div><div class="val">₹${data.grossSales.toStringAsFixed(2)}</div></div>
    <div class="kpi"><div class="lbl">Net Sales</div><div class="val">₹${data.netSales.toStringAsFixed(2)}</div></div>
    <div class="kpi"><div class="lbl">Total Orders</div><div class="val">${data.orders.length}</div></div>
    <div class="kpi"><div class="lbl">GST + Service</div><div class="val">₹${(data.taxCollected + data.serviceCollected).toStringAsFixed(2)}</div></div>
  </div>
  <div class="grid2">
    <div>
      <h2>Sales by Category</h2>
      <table><thead><tr><th>Category</th><th class="num">Revenue</th></tr></thead><tbody>${catRows.isEmpty ? '<tr><td colspan="2">No data</td></tr>' : catRows}</tbody></table>
    </div>
    <div>
      <h2>Payment Methods</h2>
      <table><thead><tr><th>Method</th><th class="num">Collected</th></tr></thead><tbody>${payRows.isEmpty ? '<tr><td colspan="2">No data</td></tr>' : payRows}</tbody></table>
    </div>
  </div>
  <h2>Order Breakdown (${data.orders.length})</h2>
  <table>
    <thead><tr><th>Order</th><th>Date & Time</th><th>Customer</th><th>Type</th><th>Items</th><th>Payment</th><th class="num">Total</th></tr></thead>
    <tbody>${orderRows.isEmpty ? '<tr><td colspan="7">No orders recorded in this period.</td></tr>' : orderRows.toString()}</tbody>
  </table>
</body>
</html>''';

  final iframe =
      web.document.createElement('iframe') as web.HTMLIFrameElement;
  iframe.style.position = 'fixed';
  iframe.style.right = '0';
  iframe.style.bottom = '0';
  iframe.style.width = '0';
  iframe.style.height = '0';
  iframe.style.border = '0';
  web.document.body?.append(iframe);

  final doc = iframe.contentDocument;
  if (doc != null) {
    doc.open();
    doc.write(html.toJS);
    doc.close();
  }
  await Future<void>.delayed(const Duration(milliseconds: 220));
  iframe.contentWindow?.focus();
  iframe.contentWindow?.print();
  Future<void>.delayed(const Duration(seconds: 60), () => iframe.remove());
  return 'Opened PDF report print / save dialog for ${data.periodLabel}.';
}
