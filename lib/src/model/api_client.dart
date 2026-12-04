import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final String? code;
  final Map<String, List<String>> fieldErrors;
  const ApiException(
    this.message, [
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
  ]);

  /// Falha de rede ou do servidor (sem resposta ou 5xx): vale tentar de novo.
  bool get isConnectionProblem => statusCode == null || statusCode! >= 500;

  /// Primeira mensagem de validação do backend para [field], se houver.
  String? fieldError(String field) => fieldErrors[field]?.firstOrNull;

  String get friendlyMessage => switch (code) {
    'PRODUCT_CODE_ALREADY_EXISTS' => 'Código interno já utilizado.',
    'BARCODE_ALREADY_EXISTS' =>
      'Código de barras já está associado a outro produto.',
    'PRODUCT_NOT_FOUND' => 'Produto não encontrado.',
    'TENANT_MISMATCH' => 'O recurso não pertence à empresa atual.',
    'PASSWORD_RESET_INVALID' =>
      'Código inválido ou expirado. Peça um novo código.',
    'PASSWORD_RESET_RATE_LIMITED' =>
      'Muitas tentativas. Aguarde alguns minutos e tente de novo.',
    'LOGIN_RATE_LIMITED' =>
      'Muitas tentativas. Tente novamente em alguns minutos.',
    'USER_DISABLED' => 'Esta conta está desativada. Fale com o administrador.',
    _ when statusCode == 429 =>
      'Muitas tentativas. Aguarde alguns minutos e tente de novo.',
    'VALIDATION_ERROR' when fieldErrors.isNotEmpty =>
      fieldErrors.values.expand((messages) => messages).join('\n'),
    _ => message,
  };

  @override
  String toString() => message;
}

/// Persiste a sessão (token + usuário) entre execuções do app.
abstract class SessionStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class SecureSessionStorage implements SessionStorage {
  const SecureSessionStorage();
  static const _key = 'admin_session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class ApiClient {
  ApiClient({
    http.Client? httpClient,
    String? baseUrl,
    SessionStorage? sessionStorage,
  }) : _http = httpClient ?? http.Client(),
       _sessionStorage = sessionStorage ?? const SecureSessionStorage(),
       baseUrl = (baseUrl ?? _configuredBaseUrl()).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  /// Ordem: --dart-define=API_URL, depois API_URL do .env, depois localhost.
  static String _configuredBaseUrl() =>
      configuredBaseUrl ?? 'http://localhost:8080';

  /// A API_URL informada no build ou no .env; null se nenhuma foi definida.
  static String? get configuredBaseUrl {
    const defined = String.fromEnvironment('API_URL');
    if (defined.isNotEmpty) return defined;
    final fromEnv = dotenv.isInitialized ? dotenv.maybeGet('API_URL') : null;
    if (fromEnv != null && fromEnv.trim().isNotEmpty) return fromEnv.trim();
    return null;
  }

  /// Envio e download de arquivos demoram mais que uma chamada comum,
  /// principalmente em rede móvel.
  static const _transferTimeout = Duration(seconds: 90);

  static final ApiClient instance = ApiClient();
  final http.Client _http;
  final SessionStorage _sessionStorage;
  final String baseUrl;
  // Token fixo só serve para desenvolvimento: nunca entra na build de release.
  String? token = kDebugMode ? const String.fromEnvironment('API_TOKEN') : null;
  Map<String, dynamic>? authenticatedUser;
  void Function()? onUnauthorized;

  bool get isAuthenticated {
    final current = token;
    if (current == null || current.isEmpty) return false;
    final expiresAt = tokenExpiration(current);
    return expiresAt == null || DateTime.now().isBefore(expiresAt);
  }

  /// Lê o claim `exp` do JWT. Retorna null se o token não for um JWT válido.
  static DateTime? tokenExpiration(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    } catch (_) {
      return null;
    }
  }

  /// Restaura a sessão salva, descartando-a se o token já expirou.
  Future<void> restoreSession() async {
    if (isAuthenticated) return;
    try {
      final raw = await _sessionStorage.read();
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw);
      final saved = data is Map ? data['token']?.toString() : null;
      if (saved == null || saved.isEmpty) return;
      token = saved;
      authenticatedUser = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : null;
      if (!isAuthenticated) clearSession();
    } catch (_) {
      clearSession();
    }
  }

  /// Atualiza os dados do usuário logado (ex.: após editar o perfil).
  Future<void> updateAuthenticatedUser(Map<String, dynamic> user) async {
    authenticatedUser = user;
    await _persistSession();
  }

  Future<void> _persistSession() async {
    try {
      await _sessionStorage.write(
        jsonEncode({'token': token, 'user': authenticatedUser}),
      );
    } catch (_) {
      // Sem armazenamento disponível: a sessão vale só até fechar o app.
    }
  }

  Map<String, String> get _headers => _headersFor(authenticated: true);

  /// Rotas públicas (login, convite, recuperação de senha) não levam o JWT:
  /// uma sessão aberta no navegador não pode interferir nelas.
  Map<String, String> _headersFor({required bool authenticated}) => {
    'Content-Type': 'application/json; charset=utf-8',
    if (authenticated && token != null && token!.isNotEmpty)
      'Authorization': 'Bearer $token',
  };

  Future<void> loginAdmin(String cpf, String senha) async {
    final data = await post('/auth/login/admin', {
      'cpf': cpf,
      'senha': senha,
    }, authenticated: false);
    await startSession(data);
  }

  /// Abre a sessão a partir de um `AuthResponse` (`{token, user}`), do login
  /// ou do aceite de convite, substituindo a sessão anterior.
  Future<void> startSession(Object? data) async {
    final received = data is Map ? data['token']?.toString() : null;
    if (received == null || received.isEmpty) {
      throw const ApiException('O servidor não retornou um token de acesso');
    }
    token = received;
    authenticatedUser = (data as Map)['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : null;
    await _persistSession();
  }

  void clearSession() {
    token = null;
    authenticatedUser = null;
    _sessionStorage.clear().catchError((_) {});
  }

  Future<Uri> authenticatedRedirect(String path) async {
    if (!isAuthenticated) {
      throw const ApiException('Faça login para continuar', 401);
    }
    final request = http.Request('GET', Uri.parse('$baseUrl$path'))
      ..followRedirects = false
      ..headers.addAll(_headers);
    try {
      final response = await _http
          .send(request)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode >= 300 && response.statusCode < 400) {
        final location = response.headers['location'];
        if (location != null && location.isNotEmpty) {
          return Uri.parse(location);
        }
      }
      final complete = await http.Response.fromStream(response);
      _decode(complete);
      throw const ApiException('O servidor não iniciou a vinculação');
    } catch (error) {
      if (error is ApiException) rethrow;
      throw const ApiException('Não foi possível iniciar a vinculação');
    }
  }

  Future<dynamic> get(String path, {Map<String, String?> query = const {}}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, Object body, {bool authenticated = true}) =>
      _send('POST', path, body: body, authenticated: authenticated);
  Future<dynamic> put(String path, Object body) =>
      _send('PUT', path, body: body);
  Future<dynamic> patch(String path, Object body) =>
      _send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> multipart(
    String method,
    String path, {
    required Map<String, String> fields,
    String? filePath,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    if (token == null || token!.isEmpty) {
      throw const ApiException('Faça login para continuar', 401);
    }
    final request = http.MultipartRequest(method, Uri.parse('$baseUrl$path'));
    request.headers.addAll({
      if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    });
    request.fields.addAll(fields);
    if (filePath != null) {
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
    } else if (fileBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName ?? 'arquivo.xlsx',
        ),
      );
    }
    try {
      final streamed = await _http.send(request).timeout(_transferTimeout);
      final response = await http.Response.fromStream(streamed);
      return _decode(response);
    } catch (error) {
      if (error is ApiException) rethrow;
      throw const ApiException('Não foi possível conectar ao servidor');
    }
  }

  Future<dynamic> multipartJson(
    String method,
    String path, {
    required Object data,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    if (token == null || token!.isEmpty) {
      throw const ApiException('Faça login para continuar', 401);
    }
    final request = http.MultipartRequest(method, Uri.parse('$baseUrl$path'));
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes(
        'data',
        utf8.encode(jsonEncode(data)),
        filename: 'data.json',
        contentType: MediaType('application', 'json'),
      ),
    );
    if (fileBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName ?? 'produto.jpg',
        ),
      );
    }
    try {
      final streamed = await _http.send(request).timeout(_transferTimeout);
      return _decode(await http.Response.fromStream(streamed));
    } catch (error) {
      if (error is ApiException) rethrow;
      throw const ApiException('Não foi possível conectar ao servidor');
    }
  }

  Future<Uint8List> download(String path) async {
    if (token == null || token!.isEmpty) {
      throw const ApiException('Faça login para continuar', 401);
    }
    try {
      final response = await _http
          .get(
            Uri.parse('$baseUrl$path'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(_transferTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _decode(response);
      }
      return response.bodyBytes;
    } catch (error) {
      if (error is ApiException) rethrow;
      throw const ApiException('Não foi possível baixar o arquivo');
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String?> query = const {},
    bool authenticated = true,
  }) async {
    if (authenticated && (token == null || token!.isEmpty)) {
      throw const ApiException('Faça login para continuar', 401);
    }
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: {
        for (final entry in query.entries)
          if (entry.value != null) entry.key: entry.value!,
      },
    );
    late http.Response response;
    try {
      final request = http.Request(method, uri)
        ..headers.addAll(_headersFor(authenticated: authenticated));
      if (body != null) request.body = jsonEncode(body);
      response = await _http
          .send(request)
          .timeout(const Duration(seconds: 20))
          .then(http.Response.fromStream);
    } catch (_) {
      throw const ApiException('Não foi possível conectar ao servidor');
    }
    return _decode(response, authenticated: authenticated);
  }

  dynamic _decode(http.Response response, {bool authenticated = true}) {
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        decoded = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final code = decoded is Map ? decoded['code']?.toString() : null;
      // Sessão encerrada pelo servidor: token vencido/revogado (401) ou
      // acesso desativado por um administrador (403 USER_DISABLED). Rotas
      // públicas respondem 401 por senha errada e não mexem na sessão.
      final sessionEnded =
          response.statusCode == 401 ||
          (response.statusCode == 403 && code == 'USER_DISABLED');
      if (authenticated && sessionEnded && (token?.isNotEmpty ?? false)) {
        clearSession();
        onUnauthorized?.call();
      }
      final message = decoded is Map
          ? (decoded['message'] ?? decoded['error'] ?? 'Operação não concluída')
                .toString()
          : 'Operação não concluída';
      final fields = <String, List<String>>{};
      if (decoded is Map && decoded['fieldErrors'] is Map) {
        for (final entry in (decoded['fieldErrors'] as Map).entries) {
          fields[entry.key.toString()] = entry.value is List
              ? (entry.value as List).map((item) => item.toString()).toList()
              : [entry.value.toString()];
        }
      }
      throw ApiException(message, response.statusCode, code, fields);
    }
    return decoded;
  }
}
