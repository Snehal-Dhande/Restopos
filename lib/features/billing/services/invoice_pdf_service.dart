import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../data/models/order_model.dart';
import '../../settings/data/restaurant_settings_repository.dart';

class InvoicePdfService {
  InvoicePdfService._();
  static final instance = InvoicePdfService._();
  static const PdfColor primary = PdfColor.fromInt(0xFF176B4D);
  static const PdfColor pale = PdfColor.fromInt(0xFFE8F3EC);
  static const PdfColor dark = PdfColor.fromInt(0xFF252525);
  static const PdfColor grey = PdfColor.fromInt(0xFF777777);

  String _date(String value) {
    final d = DateTime.tryParse(value);
    if (d == null) return value;
    final x = d.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final h = x.hour % 12 == 0 ? 12 : x.hour % 12;
    return '${x.day.toString().padLeft(2, '0')} ${months[x.month - 1]} ${x.year}, ${h.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')} ${x.hour >= 12 ? 'PM' : 'AM'}';
  }

  Future<Uint8List> generateInvoice({
    required OrderModel order,
    required String paymentMethod,
  }) async {
    final s = await RestaurantSettingsRepository.instance.getSettings();
    final pdf = pw.Document();
    final rows = order.items.map((item) {
      final name = item['name']?.toString() ?? 'Item';
      final qty =
          (item['quantity'] as num?)?.toDouble() ??
          (item['qty'] as num?)?.toDouble() ??
          1;
      final price = (item['price'] as num?)?.toDouble() ?? 0;
      return [
        name,
        qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2),
        'Rs. ${price.toStringAsFixed(2)}',
        'Rs. ${(qty * price).toStringAsFixed(2)}',
      ];
    }).toList();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              color: primary,
              child: pw.Column(
                children: [
                  pw.Text(
                    s.restaurantName,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 23,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    s.address,
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10,
                    ),
                  ),
                  if (s.phone.trim().isNotEmpty)
                    pw.Text(
                      'Phone: ${s.phone}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  if (s.gstStatus == 'Registered' && s.gstin.trim().isNotEmpty)
                    pw.Text(
                      'GSTIN: ${s.gstin}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    )
                  else
                    pw.Text(
                      'GST status: ${s.gstStatus}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                      ),
                    ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Center(
              child: pw.Text(
                s.gstStatus == 'Registered' ? 'INVOICE' : 'ORDER RECEIPT',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: primary,
                ),
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              color: pale,
              child: pw.Column(
                children: [
                  _info('Invoice / Order Number', order.orderNumber),
                  _info('Date & Time', _date(order.createdAt)),
                  _info('Order Type', order.orderType),
                  _info('Payment Method', paymentMethod),
                  _info('Payment Status', 'PAID'),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'ORDER DETAILS',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 13,
                color: dark,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Qty', 'Price', 'Amount'],
              data: rows,
              headerDecoration: const pw.BoxDecoration(color: primary),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9, color: dark),
              cellPadding: const pw.EdgeInsets.all(9),
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            ),
            pw.SizedBox(height: 20),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.SizedBox(
                width: 245,
                child: pw.Column(
                  children: [
                    _amount('Subtotal', order.subtotal),
                    _amount(
                      s.gstStatus == 'Registered'
                          ? 'Tax'
                          : 'Tax (provisional demo)',
                      order.tax,
                    ),
                    pw.Divider(color: primary),
                    _amount('Grand Total', order.total, bold: true),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            if (s.gstStatus != 'Registered')
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(8),
                color: PdfColors.amber100,
                child: pw.Text(
                  'GST registration is not confirmed. This is a payment receipt, not a verified GST tax invoice. Tax shown is provisional.',
                  style: const pw.TextStyle(fontSize: 8, color: dark),
                ),
              ),
            pw.SizedBox(height: 8),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              color: pale,
              child: pw.Center(
                child: pw.Text(
                  'THANK YOU FOR VISITING!',
                  style: pw.TextStyle(
                    color: primary,
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return pdf.save();
  }

  pw.Widget _info(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: grey)),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: dark,
            ),
          ),
        ),
      ],
    ),
  );

  pw.Widget _amount(String label, double value, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: bold ? 13 : 10,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              'Rs. ${value.toStringAsFixed(2)}',
              style: pw.TextStyle(
                fontSize: bold ? 13 : 10,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );

  Future<void> printInvoice({
    required OrderModel order,
    required String paymentMethod,
  }) async {
    final bytes = await generateInvoice(
      order: order,
      paymentMethod: paymentMethod,
    );
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> shareInvoice({
    required OrderModel order,
    required String paymentMethod,
  }) async {
    final bytes = await generateInvoice(
      order: order,
      paymentMethod: paymentMethod,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Invoice_${order.orderNumber}.pdf',
    );
  }
}
