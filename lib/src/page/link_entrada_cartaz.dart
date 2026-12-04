import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../model/link_entrada.dart';

/// Cartaz A4 em retrato para colar na parede do condomínio: nome da loja
/// ([nomeLoja], o `nomeFantasia` exibido no painel), Condomínio, QR grande (13 cm), instrução, código e domínio.
///
/// Pensado para impressora comum, inclusive preto e branco: o contraste vem da
/// tinta escura sobre o papel; o Azul Seta aparece só na faixa da marca.
Future<Uint8List> gerarCartazLinkEntrada({
  required LinkEntrada link,
  String? nomeLoja,
}) async {
  final url = link.url;
  if (url == null) {
    throw StateError('O cartaz precisa da URL do link.');
  }
  const tinta = PdfColor.fromInt(0xFF171C24);
  const tintaSuave = PdfColor.fromInt(0xFF414855);
  const divisoria = PdfColor.fromInt(0xFFC2C9D6);
  const azulSeta = PdfColor.fromInt(0xFF0070D0);

  final doc = pw.Document(
    title: 'Cartaz - ${link.condominioNome}',
    author: nomeLoja ?? 'Painel 24/7',
    creator: 'Painel 24/7',
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 40),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // Sem nome da loja configurado, o Condomínio vira o título.
          pw.Text(
            nomeLoja ?? link.condominioNome,
            textAlign: pw.TextAlign.center,
            maxLines: 2,
            style: pw.TextStyle(
              fontSize: 30,
              fontWeight: pw.FontWeight.bold,
              color: tinta,
            ),
          ),
          if (nomeLoja != null) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              link.condominioNome,
              textAlign: pw.TextAlign.center,
              maxLines: 2,
              style: const pw.TextStyle(fontSize: 18, color: tintaSuave),
            ),
          ],
          pw.Spacer(),
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
            ),
            data: url,
            width: 13 * PdfPageFormat.cm,
            height: 13 * PdfPageFormat.cm,
            color: PdfColors.black,
            backgroundColor: PdfColors.white,
            // Margem branca bem acima dos 4 módulos pedidos pelo padrão.
            padding: const pw.EdgeInsets.all(PdfPageFormat.cm),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Aponte a câmera do celular',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 30,
              fontWeight: pw.FontWeight.bold,
              color: tinta,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'e entre no condomínio pelo App 24/7.',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 16, color: tintaSuave),
          ),
          pw.Spacer(),
          pw.Container(
            padding: const pw.EdgeInsets.only(top: 16),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: divisoria)),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'Se o app pedir, digite o código',
                  style: const pw.TextStyle(fontSize: 12, color: tintaSuave),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  link.codigoFormatado,
                  style: pw.TextStyle(
                    fontSize: 28,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 2,
                    color: tinta,
                  ),
                ),
                if (link.dominio != null) ...[
                  pw.SizedBox(height: 8),
                  pw.Text(
                    link.dominio!,
                    style: const pw.TextStyle(fontSize: 12, color: tintaSuave),
                  ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 8),
            decoration: const pw.BoxDecoration(
              color: azulSeta,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Text(
              'App 24/7',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                fontStyle: pw.FontStyle.italic,
                color: PdfColors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}
