import 'package:flutter/services.dart';

/// Máscara de quantidade digitada da esquerda para a direita: só dígitos,
/// uma vírgula decimal (o ponto vira vírgula) e no máximo [decimalDigits]
/// casas. Com [signed], aceita o sinal de menos no início. Não usa separador
/// de milhar, porque `DecimalValue.parse` não o aceita.
class QuantityInputFormatter extends TextInputFormatter {
  const QuantityInputFormatter({
    this.decimalDigits = 3,
    this.signed = false,
    this.maxIntegerDigits = 9,
  });

  final int decimalDigits;
  final bool signed;
  final int maxIntegerDigits;

  String apply(String text) {
    final raw = text.trim().replaceAll('.', ',');
    final negative = signed && raw.startsWith('-');
    final clean = raw.replaceAll(RegExp(r'[^\d,]'), '');
    final comma = clean.indexOf(',');
    var integer = comma < 0 ? clean : clean.substring(0, comma);
    var decimal = comma < 0
        ? ''
        : clean.substring(comma + 1).replaceAll(',', '');
    if (integer.length > maxIntegerDigits) {
      integer = integer.substring(0, maxIntegerDigits);
    }
    if (decimal.length > decimalDigits) {
      decimal = decimal.substring(0, decimalDigits);
    }
    final hasComma = comma >= 0 && decimalDigits > 0;
    if (hasComma && integer.isEmpty) integer = '0';
    return '${negative ? '-' : ''}$integer${hasComma ? ',$decimal' : ''}';
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = apply(newValue.text);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
