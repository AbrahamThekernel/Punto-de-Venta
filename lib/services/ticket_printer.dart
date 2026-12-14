import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/data.dart';

/// Línea de producto para mostrar en el ticket.
class TicketLine {
  const TicketLine({
    required this.producto,
    required this.cantidad,
    required this.precioUnitario,
  });

  final String producto;
  final int cantidad;
  final double precioUnitario;

  double get subtotal => cantidad * precioUnitario;
}

/// Datos necesarios para generar un ticket imprimible.
class TicketData {
  const TicketData({
    required this.fecha,
    required this.medio,
    required this.total,
    this.titulo = 'COMPROBANTE DE PAGO',
    this.appName = 'PUNTO DE VENTA',
    this.folio,
    this.recibido,
    this.cambio = 0,
    this.referencia,
    this.esCredito = false,
    this.lineas = const <TicketLine>[],
    this.nota,
  });

  final String titulo;
  final String appName;
  final DateTime fecha;
  final int? folio;
  final String medio;
  final double total;
  final double? recibido;
  final double cambio;
  final String? referencia;
  final bool esCredito;
  final List<TicketLine> lineas;
  final String? nota;
}

/// Genera un ticket PDF de 80 mm y lo envía a la impresora del sistema.
class TicketPrinter {
  TicketPrinter._();

  /// Ancho típico de una impresora térmica de ticket.
  static const double ticketWidthMm = 80;
  static const double ticketHeightMm = 200;

  /// Genera el PDF del ticket y lo devuelve en memoria.
  ///
  /// Sirve para pruebas y para compartir el archivo sin abrir el diálogo de
  /// impresión; [printTicket] usa el mismo documento.
  static Future<Uint8List> generarPdf(TicketData data) {
    return _construir(data).save();
  }

  /// Genera el PDF y abre el diálogo de impresión (`printing`).
  ///
  /// No imprime sin acción del usuario y no lanza un mensaje de éxito si la
  /// plataforma no puede abrir la impresora; el llamador debe manejar errores.
  static Future<void> printTicket(TicketData data) async {
    final doc = _construir(data);
    final pageFormat = _formato();
    await Printing.layoutPdf(
      name: 'ticket.pdf',
      format: pageFormat,
      onLayout: (_) async => doc.save(),
    );
  }

  /// Formato de 80 mm usado por el ticket y por el diálogo de impresión.
  static PdfPageFormat _formato() => PdfPageFormat(
    ticketWidthMm * PdfPageFormat.mm,
    ticketHeightMm * PdfPageFormat.mm,
    marginAll: 6 * PdfPageFormat.mm,
  );

  /// Construye el documento PDF con los datos del ticket.
  static pw.Document _construir(TicketData data) {
    final doc = pw.Document(title: data.titulo);

    final pageFormat = _formato();

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(8),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                data.appName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                data.titulo,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Divider(),
              _infoLinea('Fecha', _fechaHora(data.fecha)),
              if (data.folio != null && data.folio! > 0)
                _infoLinea('Folio', '${data.folio}'),
              _infoLinea('Medio', data.medio),
              if (data.esCredito) _infoLinea('Crédito', 'SI'),
              if (data.referencia != null && data.referencia!.trim().isNotEmpty)
                _infoLinea('Referencia', data.referencia!.trim()),
              if (data.lineas.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Divider(),
                for (final linea in data.lineas) _lineaProducto(linea),
              ],
              pw.SizedBox(height: 4),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TOTAL',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    formatearMoneda(data.total),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              if (data.recibido != null) ...[
                _infoLinea('Recibido', formatearMoneda(data.recibido!)),
                _infoLinea('Cambio', formatearMoneda(data.cambio)),
              ],
              pw.SizedBox(height: 6),
              if (data.nota != null && data.nota!.trim().isNotEmpty)
                pw.Text(
                  data.nota!.trim(),
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7),
                ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Gracias por su compra',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8),
              ),
            ],
          );
        },
      ),
    );

    return doc;
  }

  static pw.Widget _infoLinea(String etiqueta, String valor) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(etiqueta, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(valor, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }

  static pw.Widget _lineaProducto(TicketLine linea) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(linea.producto, style: const pw.TextStyle(fontSize: 8)),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${linea.cantidad} x ${formatearMoneda(linea.precioUnitario)}',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text(
                formatearMoneda(linea.subtotal),
                style: const pw.TextStyle(fontSize: 8),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _fechaHora(DateTime fecha) {
    final local = fecha.toLocal();
    final dia = local.day.toString().padLeft(2, '0');
    final mes = local.month.toString().padLeft(2, '0');
    final anio = local.year.toString();
    final hora = local.hour.toString().padLeft(2, '0');
    final minuto = local.minute.toString().padLeft(2, '0');
    return '$dia/$mes/$anio $hora:$minuto';
  }
}
