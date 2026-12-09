import 'package:app_24por7/core/navigation/app_routes.dart';
import 'package:app_24por7/core/navigation/welcome_state.dart';
import 'package:app_24por7/core/theme/app_motion.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/core/theme/branding_config.dart';
import 'package:app_24por7/core/widgets/brand_logo.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/empresa_branding.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;

Future<void> main() async {
  // URLs sem `#` na web (`/convite-equipe?token=...`, `/equipe`); o hosting
  // devolve o index.html para qualquer caminho, então F5 funciona.
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  // Continua o splash nativo, com o logo parado, enquanto a inicialização
  // ocupa a thread de interface: girar aqui sairia travado.
  runApp(const _Splash(spin: false));
  await dotenv.load(fileName: '.env', isOptional: true);
  // Build de release sem API_URL tentaria o localhost do próprio aparelho.
  if (kReleaseMode && ApiClient.configuredBaseUrl == null) {
    runApp(const _MissingApiUrl());
    return;
  }
  tz.initializeTimeZones();
  await initializeDateFormatting('pt_BR');
  await ApiClient.instance.restoreSession();
  await WelcomeState.load();
  // Quem já usa o painel não precisa de boas-vindas ao sair e voltar.
  if (ApiClient.instance.isAuthenticated) await WelcomeState.markSeen();
  // Não bloqueia a abertura: o tema atualiza quando o branding chegar.
  loadBranding();
  ApiClient.instance.onUnauthorized = () {
    resetBranding();
    appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  };
  // Com tudo pronto, as setas dão uma volta inteira, sem engasgos, e param
  // na pose do logo antes de o painel entrar.
  runApp(const _Splash(spin: true));
  await Future<void>.delayed(AppMotion.splashMin);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BrandingConfig>(
    valueListenable: brandingNotifier,
    builder: (context, branding, _) => BrandingScope(
      branding: branding,
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        title: branding.displayName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    ),
  );
}

class _Splash extends StatelessWidget {
  const _Splash({required this.spin});
  final bool spin;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      // Antes do MaterialApp não há Theme: segue o modo do sistema direto.
      color:
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark
          ? darkScheme.surface
          : lightScheme.surface,
      child: Center(
        child: BrandLogo(
          size: 160,
          animated: spin,
          cycles: 1,
          turnDuration: AppMotion.splashMin,
        ),
      ),
    ),
  );
}

class _MissingApiUrl extends StatelessWidget {
  const _MissingApiUrl();

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xFFFFFFFF),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Este aplicativo foi gerado sem o endereço do servidor.\n'
            'Gere a build de novo informando --dart-define=API_URL=...',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF1A1A1A), fontSize: 16),
          ),
        ),
      ),
    ),
  );
}
