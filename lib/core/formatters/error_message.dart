import 'package:app_24por7/src/model/api_client.dart';

/// Texto de erro para mostrar ao usuário. Erros da API usam a mensagem
/// traduzida (códigos conhecidos e erros de validação por campo); qualquer
/// outra falha vira um aviso genérico, sem expor detalhes técnicos.
String errorMessage(Object? error) => error is ApiException
    ? error.friendlyMessage
    : 'Algo deu errado. Tente de novo.';
