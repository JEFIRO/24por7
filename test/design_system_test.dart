import 'dart:async';
import 'package:app_24por7/core/formatters/app_formatters.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/core/theme/branding_config.dart';
import 'package:app_24por7/core/widgets/app_polling.dart';
import 'package:app_24por7/core/widgets/async_state.dart';
import 'package:app_24por7/src/page/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  test('formatters preserve canonical decimal and use Sao Paulo time', () {
    expect(AppFormatters.currencyText('10.165750'), 'R\$ 10,17');
    expect(
      AppFormatters.dateTime(DateTime.parse('2026-08-30T11:00:00Z')),
      '30/08/2026 08:00',
    );
  });

  testWidgets('shared error state exposes a retry action', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppErrorState(
            message: 'Falha controlada',
            onRetry: () => retries++,
          ),
        ),
      ),
    );
    expect(find.text('Não foi possível carregar os dados'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    expect(retries, 1);
  });

  testWidgets('mobile shell uses five-item bottom navigation', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BrandingScope(
        branding: BrandingConfig.fallback,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomePage(initialLocation: '/mais'),
        ),
      ),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Operação'), findsOneWidget);
    expect(find.text('Produtos'), findsOneWidget);
    expect(find.text('Estoque'), findsOneWidget);
    expect(find.text('Mais'), findsWidgets);
  });

  testWidgets('desktop shell uses grouped expanded sidebar', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BrandingScope(
        branding: const BrandingConfig(displayName: 'Mercado Firenze'),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomePage(initialLocation: '/mais'),
        ),
      ),
    );

    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('Mercado Firenze'), findsOneWidget);
    expect(find.text('CATÁLOGO'), findsOneWidget);
    // A sidebar rola; os últimos grupos podem ficar abaixo da dobra em 900px.
    await tester.scrollUntilVisible(
      find.text('INTEGRAÇÕES'),
      200,
      scrollable: find
          .ancestor(
            of: find.text('CATÁLOGO'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('INTEGRAÇÕES'), findsOneWidget);
  });

  test('tema escuro remapeia os papéis e mantém a marca', () {
    final dark = AppTheme.dark();
    final colors = dark.extension<AppThemeColors>()!;
    expect(dark.brightness, Brightness.dark);
    expect(dark.colorScheme.surface, darkScheme.surface);
    expect(dark.scaffoldBackgroundColor, darkScheme.surface);
    expect(dark.appBarTheme.backgroundColor, darkScheme.surface);
    expect(colors.successSoft, isNot(AppColors.successSoft));
    expect(colors.brand, AppTheme.light().extension<AppThemeColors>()!.brand);
    expect(dark.colorScheme.tertiary, lightScheme.tertiary);
  });

  testWidgets('segue o modo escuro do sistema', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    late ColorScheme scheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: Builder(
          builder: (context) {
            scheme = Theme.of(context).colorScheme;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(scheme.surface, darkScheme.surface);
  });

  testWidgets('polling para em segundo plano e atualiza ao voltar', (
    tester,
  ) async {
    var ticks = 0;
    final polling = AppPolling(
      interval: const Duration(seconds: 20),
      onTick: () => ticks++,
    );

    await tester.pump(const Duration(seconds: 20));
    expect(ticks, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(polling.active, isFalse);
    await tester.pump(const Duration(minutes: 2));
    expect(ticks, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(ticks, 2);
    expect(polling.active, isTrue);
    polling.dispose();
    expect(polling.active, isFalse);
  });

  testWidgets('polling não sobrepõe atualizações ainda em andamento', (
    tester,
  ) async {
    var started = 0;
    final pending = Completer<void>();
    final polling = AppPolling(
      interval: const Duration(seconds: 20),
      onTick: () {
        started++;
        return pending.future;
      },
    );

    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 20));
    expect(started, 1);

    pending.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(started, 2);
    polling.dispose();
  });
}
