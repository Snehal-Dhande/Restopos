import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/order_model.dart';

class InvoiceService {
  static const String restaurantName = 'RestoPOS Restaurant';
  static const String restaurantAddress = 'Pune, Maharashtra, India';
  static const String restaurantPhone = '+91 00000 00000';

  // Generate PDF invoice.
  static Future<Uint8List> generateInvoice(OrderModel order) async {
    final pdf = pw.Document();

    final green = PdfColors.green800;
    final lightGreen = PdfColors.green50;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Restaurant header.
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(22),
                decoration: pw.BoxDecoration(
                  color: green,
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      restaurantName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 25,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 7),
                    pw.Text(
                      restaurantAddress,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                      ),
                    ),
                    pw.Text(
                      restaurantPhone,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 25),

              pw.Center(
                child: pw.Text(
                  'INVOICE / RECEIPT',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: green,
                  ),
                ),
              ),

              pw.SizedBox(height: 22),

              // Invoice information.
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _label('Invoice Number'),
                      _value('INV-${order.orderNumber}'),
                      pw.SizedBox(height: 12),
                      _label('Order Number'),
                      _value(order.orderNumber),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      _label('Invoice Date'),
                      _value(_formatDate(order.createdAt)),
                      pw.SizedBox(height: 12),
                      _label('Order Type'),
                      _value(order.orderType),
                    ],
                  ),
                ],
              ),

              pw.SizedBox(height: 25),

              // Items table header.
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                color: lightGreen,
                child: pw.Row(
                  children: [
                    pw.Expanded(flex: 4, child: _tableHeader('Item')),
                    pw.Expanded(child: _tableHeader('Qty')),
                    pw.Expanded(flex: 2, child: _tableHeader('Price')),
                    pw.Expanded(flex: 2, child: _tableHeader('Amount')),
                  ],
                ),
              ),

              // Order items.
              ...order.items.map((item) {
                final name = item['name']?.toString() ?? 'Item';
                final quantity = (item['quantity'] as num).toInt();
                final price = (item['price'] as num).toDouble();
                final amount = price * quantity;

                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.grey300),
                    ),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Expanded(flex: 4, child: pw.Text(name)),
                      pw.Expanded(child: pw.Text('$quantity')),
                      pw.Expanded(flex: 2, child: pw.Text(_money(price))),
                      pw.Expanded(flex: 2, child: pw.Text(_money(amount))),
                    ],
                  ),
                );
              }),

              pw.SizedBox(height: 25),

              // Amount summary.
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.SizedBox(
                  width: 230,
                  child: pw.Column(
                    children: [
                      _totalRow('Subtotal', order.subtotal),
                      _totalRow('GST', order.tax),
                      pw.Divider(color: green),
                      _totalRow(
                        'Grand Total',
                        order.total,
                        bold: true,
                        color: green,
                      ),
                    ],
                  ),
                ),
              ),

              pw.SizedBox(height: 25),

              // Payment details.
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(15),
                decoration: pw.BoxDecoration(
                  color: lightGreen,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Payment Details',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: green,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Payment Method: '
                      '${order.paymentMethod ?? 'Not recorded'}',
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Payment Status: '
                      '${order.paymentStatus.toUpperCase()}',
                    ),
                  ],
                ),
              ),

              pw.Spacer(),

              pw.Divider(color: PdfColors.grey400),

              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text(
                      'Thank you for dining with us!',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: green,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Generated by RestoPOS',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  // Small label.
  static pw.Widget _label(String text) {
    return pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
    );
  }

  // Bold value.
  static pw.Widget _value(String text) {
    return pw.Text(
      text,
      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
    );
  }

  // Table heading.
  static pw.Widget _tableHeader(String text) {
    return pw.Text(
      text,
      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
    );
  }

  // Amount row.
  static pw.Widget _totalRow(
    String label,
    double amount, {
    bool bold = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color,
            ),
          ),
          pw.Text(
            _money(amount),
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Currency formatting.
  static String _money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  // Date formatting.
  static String _formatDate(String date) {
    final parsed = DateTime.tryParse(date);

    if (parsed == null) {
      return date;
    }

    final local = parsed.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  // Preview and print invoice.
  static Future<void> previewInvoice(OrderModel order) async {
    final bytes = await generateInvoice(order);

    await Printing.layoutPdf(
      name: 'Invoice-${order.orderNumber}.pdf',
      onLayout: (format) async => bytes,
    );
  }

  // Share invoice PDF.
  static Future<void> shareInvoice(OrderModel order) async {
    final bytes = await generateInvoice(order);

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Invoice-${order.orderNumber}.pdf',
    );
  }
}
