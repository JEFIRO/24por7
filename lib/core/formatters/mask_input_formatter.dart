import 'package:flutter/services.dart';

/// Máscara numérica de digitação: cada `#` recebe um dígito e o resto do
/// padrão entra sozinho. Ex.: `###.###.###-##` para CPF.
class MaskInputFormatter extends TextInputFormatter {
  const MaskInputFormatter(this.mask);
  final String mask;

  static const cpf = MaskInputFormatter('###.###.###-##');
  static const cnpj = MaskInputFormatter('##.###.###/####-##');
  static const cep = MaskInputFormatter('#####-###');

  /// Fixo `(11) 3333-4444` até 10 números; celular `(11) 98765-4321` com 11.
  static const phone = _PhoneMaskFormatter();
  static const date = MaskInputFormatter('##/##/####');

  /// Chave de acesso da NF-e: 44 dígitos em 11 grupos de 4.
  static const chaveNfe = MaskInputFormatter(
    '#### #### #### #### #### #### #### #### #### #### ####',
  );

  String apply(String text) {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    final out = StringBuffer();
    var i = 0;
    for (final char in mask.split('')) {
      if (i >= digits.length) break;
      out.write(char == '#' ? digits[i++] : char);
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = apply(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _PhoneMaskFormatter extends MaskInputFormatter {
  const _PhoneMaskFormatter() : super('(##) #####-####');

  @override
  String apply(String text) {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return digits.length <= 10
        ? const MaskInputFormatter('(##) ####-####').apply(digits)
        : super.apply(digits);
  }
}
