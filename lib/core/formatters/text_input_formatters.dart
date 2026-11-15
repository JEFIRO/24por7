import 'package:flutter/services.dart';

/// Converte tudo para maiúsculas enquanto digita (UF, siglas).
class UpperCaseInputFormatter extends TextInputFormatter {
  const UpperCaseInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

/// Endereço MAC no formato `AA:BB:CC:DD:EE:FF`: aceita só hexadecimal,
/// põe os dois-pontos sozinho e para em 12 dígitos. Converte o formato com
/// hífen (`aa-bb-…`) que alguns equipamentos exibem.
class MacAddressInputFormatter extends TextInputFormatter {
  const MacAddressInputFormatter();

  String apply(String text) {
    final hex = text.toUpperCase().replaceAll(RegExp('[^0-9A-F]'), '');
    final limited = hex.length > 12 ? hex.substring(0, 12) : hex;
    final out = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i > 0 && i.isEven) out.write(':');
      out.write(limited[i]);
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
