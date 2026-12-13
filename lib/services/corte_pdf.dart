import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/caja_store.dart';
import '../data/cortes_store.dart';

/// Genera y guarda el reporte PDF de un corte de caja cerrado.
class CortePdf {
  CortePdf._();

  static const PdfColor _azul = PdfColor.fromInt(0xFF1E4FA3);
  static const PdfColor _azulClaro = PdfColor.fromInt(0xFFE8F1FF);
  static const PdfColor _gris = PdfColor.fromInt(0xFF555555);

  /// Construye el documento PDF con el resumen y todas las ventas del corte.
  static Future<Uint8List> generar(CorteDetalle detalle) async {
    final corte = detalle.corte;
    final doc = pw.Document(title: 'Corte de caja #${corte.id}');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 42),
        header: (context) => _encabezado(corte),
        footer: (context) => _pie(context, corte),
        build: (context) => [
          pw.SizedBox(height: 6),
          _tituloSeccion('RESUMEN DEL CORTE'),
          pw.SizedBox(height: 6),
          _resumen(corte),
          pw.SizedBox(height: 14),
          _tituloSeccion('VENTAS POR MEDIO DE PAGO'),
          pw.SizedBox(height: 6),
          _totalesPorMedio(corte),
          pw.SizedBox(height: 18),
          _tituloSeccion(
            'VENTAS DEL CORTE (${detalle.ventas.length})',
          ),
          pw.SizedBox(height: 6),
          if (detalle.ventas.isEmpty)
            pw.Text(
              'Este corte no tiene ventas registradas.',
              style: const pw.TextStyle(fontSize: 10, color: _gris),
            )
          else
            for (final venta in detalle.ventas) ...[
              _venta(venta),
              pw.SizedBox(height: 8),
            ],
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _azulClaro,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Text(
              'Documento generado desde la app Punto de Venta. '
              'Los importes están en pesos mexicanos (MXN).',
              style: const pw.TextStyle(fontSize: 8.5, color: _gris),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Abre el diálogo del sistema para guardar o compartir el PDF.
  ///
  /// En la web descarga el archivo; en Android abre la hoja de compartir para
  /// guardarlo en Archivos, Drive u otra aplicación. Si compartir no está
  /// disponible, se ofrece el diálogo de impresión (que también permite
  /// guardar como PDF).
  static Future<void> descargar(CorteDetalle detalle) async {
    final bytes = await generar(detalle);
    final nombre =
        'corte_${detalle.corte.id}_${_fechaArchivo(detalle.corte.fecha)}.pdf';

    Future<void> imprimir() => Printing.layoutPdf(
      name: nombre,
      onLayout: (_) async => bytes,
    );

    try {
      final compartido = await Printing.sharePdf(
        bytes: bytes,
        filename: nombre,
        subject: 'Corte de caja #${detalle.corte.id}',
      );
      if (!compartido) await imprimir();
    } catch (_) {
      await imprimir();
    }
  }

  static pw.Widget _encabezado(CorteHistorico corte) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'PUNTO DE VENTA',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: _azul,
                  ),
                ),
                pw.Text(
                  'REPORTE DE CORTE DE CAJA',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'Corte #${corte.id}',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _fechaLarga(corte.fecha),
                  style: const pw.TextStyle(fontSize: 9, color: _gris),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Divider(color: _azul, thickness: 1.4),
      ],
    );
  }

  static pw.Widget _pie(pw.Context context, CorteHistorico corte) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Divider(color: PdfColors.grey400, thickness: 0.6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Corte #${corte.id} · ${_fechaLarga(corte.fecha)}',
              style: const pw.TextStyle(fontSize: 8, color: _gris),
            ),
            pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _gris),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _tituloSeccion(String texto) {
    return pw.Text(
      texto,
      style: pw.TextStyle(
        fontSize: 11,
        fontWeight: pw.FontWeight.bold,
        color: _azul,
        letterSpacing: 0.8,
      ),
    );
  }

  static pw.Widget _resumen(CorteHistorico corte) {
    final filas = <List<String>>[
      ['Apertura', _fechaHora(corte.apertura)],
      ['Cierre', corte.cierre == null ? '—' : _fechaHora(corte.cierre!)],
      ['Usuario', corte.usuario.isEmpty ? '—' : corte.usuario],
      ['Fondo inicial', _moneda(corte.fondoInicial)],
      ['Ventas cobradas', _moneda(corte.totalVentas)],
      ['Surtidos del periodo', _moneda(corte.totalSurtidos)],
      ['Saldo', _moneda(corte.saldo)],
      ['Efectivo esperado', _moneda(corte.efectivoEsperado)],
      ['Efectivo contado', _moneda(corte.efectivoContado)],
      [
        'Diferencia (${corte.etiquetaArqueo})',
        corte.diferencia == null ? '—' : _moneda(corte.diferencia!.abs()),
      ],
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        children: [
          for (final fila in filas)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 1.6),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      fila[0],
                      style: const pw.TextStyle(fontSize: 9.5, color: _gris),
                    ),
                  ),
                  pw.Expanded(
                    flex: 4,
                    child: pw.Text(
                      fila[1],
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _totalesPorMedio(CorteHistorico corte) {
    final filas = <List<String>>[
      ['Medio de pago', 'Pagos', 'Importe'],
      for (final entry in corte.totalesPorMedio.entries)
        [
          entry.key.label,
          '${corte.conteo(entry.key)}',
          _moneda(entry.value),
        ],
      ['TOTAL', '${corte.numPagos}', _moneda(corte.totalVentas)],
    ];

    return _tabla(filas, anchos: const [4, 1.3, 2.2], encabezado: true);
  }

  static pw.Widget _venta(CorteVenta venta) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '#${venta.folio} · ${_hora(venta.fecha)} · ${venta.medioPago}',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                _moneda(venta.total),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _azul,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          if (venta.lineas.isEmpty)
            pw.Text(
              venta.concepto == 'PAGO'
                  ? 'Pago registrado sin detalle de productos.'
                  : 'Venta sin detalle de productos.',
              style: const pw.TextStyle(fontSize: 8.5, color: _gris),
            )
          else
            _tabla(
              [
                ['Producto', 'Cant.', 'P. unitario', 'Importe'],
                for (final linea in venta.lineas)
                  [
                    linea.producto,
                    '${linea.cantidad}',
                    _moneda(linea.precioUnitario),
                    _moneda(linea.subtotal),
                  ],
              ],
              anchos: const [4, 1, 1.7, 1.9],
              encabezado: true,
              compacta: true,
            ),
        ],
      ),
    );
  }

  static pw.Widget _tabla(
    List<List<String>> filas, {
    required List<double> anchos,
    bool encabezado = false,
    bool compacta = false,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        for (var i = 0; i < anchos.length; i++)
          i: pw.FlexColumnWidth(anchos[i]),
      },
      children: [
        for (var f = 0; f < filas.length; f++)
          pw.TableRow(
            decoration:
                encabezado && f == 0
                    ? const pw.BoxDecoration(color: _azulClaro)
                    : null,
            children: [
              for (var c = 0; c < filas[f].length; c++)
                pw.Padding(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: compacta ? 2 : 3.5,
                  ),
                  child: pw.Text(
                    filas[f][c],
                    textAlign: c == 0
                        ? pw.TextAlign.left
                        : pw.TextAlign.right,
                    style: pw.TextStyle(
                      fontSize: compacta ? 8 : 9,
                      fontWeight:
                          encabezado && f == 0
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  static String _moneda(double? valor) {
    if (valor == null) return '—';
    return '\$${valor.toStringAsFixed(2)}';
  }

  static String _dos(int valor) => valor.toString().padLeft(2, '0');

  static String _fechaHora(DateTime fecha) {
    final local = fecha.toLocal();
    return '${_dos(local.day)}/${_dos(local.month)}/${local.year} '
        '${_dos(local.hour)}:${_dos(local.minute)}';
  }

  static String _hora(DateTime fecha) {
    final local = fecha.toLocal();
    return '${_dos(local.hour)}:${_dos(local.minute)}';
  }

  static String _fechaLarga(DateTime fecha) {
    final local = fecha.toLocal();
    return '${_dos(local.day)}/${_dos(local.month)}/${local.year}';
  }

  static String _fechaArchivo(DateTime fecha) {
    final local = fecha.toLocal();
    return '${local.year}-${_dos(local.month)}-${_dos(local.day)}';
  }
}
