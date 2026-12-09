import 'package:app_24por7/src/model/mercado_pago_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('setup distinguishes linked account from configured Point', () {
    final value = MercadoPagoSetup.fromJson({
      'contaVinculada': true,
      'maquininhaVinculada': false,
      'configuracaoCompleta': false,
      'quantidadeTerminais': 3,
      'quantidadeMaquininhasVinculadas': 0,
      'dataVinculacao': '2026-09-04T12:00:00Z',
    });

    expect(value.contaVinculada, isTrue);
    expect(value.maquininhaVinculada, isFalse);
    expect(value.quantidadeTerminais, 3);
  });

  test('Point keeps correlation with internal Terminal', () {
    final value = MercadoPagoPoint.fromJson({
      'id': 'PAX_A910__123',
      'externalPosId': 'Entrada',
      'vinculado': true,
      'terminalInternoId': 'terminal-1',
    });

    expect(value.id, 'PAX_A910__123');
    expect(value.vinculado, isTrue);
    expect(value.terminalInternoId, 'terminal-1');
  });

  test('Point com externalPosId vazio é exibida pelo posId', () {
    final point = MercadoPagoPoint.fromJson({
      'id': 'PAX_Q92__Q92-1734013204',
      'posId': '135502071',
      'externalPosId': '',
      'vinculado': false,
    });

    expect(point.externalPosId, isNull);
    expect(point.label, 'Point 135502071');
  });
}
