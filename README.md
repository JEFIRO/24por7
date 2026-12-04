# Painel 24/7

Painel administrativo e operacional dos mercados autônomos 24/7: catálogo de
produtos, estoque central e dos condomínios, notas fiscais de entrada,
promoções, inventário, vendas e monitoramento dos terminais. Feito em Flutter
para Android e Web.

Documentação de produto e design: [PRODUCT.md](PRODUCT.md),
[DESIGN.md](DESIGN.md) e [docs/telas.md](docs/telas.md).

## Requisitos

- Flutter 3.41 (canal stable)
- A API do 24/7 em execução

## Configuração

O endereço da API vem, nesta ordem, de:

1. `--dart-define=API_URL=https://...` no comando de build ou run;
2. `API_URL` no arquivo `.env`;
3. `http://localhost:8080` (só em desenvolvimento).

```bash
cp .env.example .env   # obrigatório: o .env é um asset do app
```

O `.env` é empacotado dentro do app e pode ser lido por qualquer pessoa.
Não coloque segredos nele.

## Rodar

```bash
flutter pub get
flutter run                 # Android
flutter run -d chrome       # Web
```

No emulador Android, `localhost` é o próprio emulador: use
`API_URL=http://10.0.2.2:8080`.

## Testes

```bash
flutter analyze
flutter test
```

## Build de release

Uma build de release sem `API_URL` abre com um aviso em vez do painel.

```bash
flutter build apk --release --dart-define=API_URL=https://api.exemplo.com
flutter build web --release --dart-define=API_URL=https://api.exemplo.com
```

Para assinar o APK com a sua chave, copie `android/key.properties.example`
para `android/key.properties` e preencha. Sem esse arquivo o APK sai assinado
com a chave de debug, que não é aceita na Play Store.

## Estrutura

- `lib/core/`: tema, formatadores e widgets compartilhados
- `lib/src/model/`: modelos e repositórios (acesso à API via `ApiClient`)
- `lib/src/page/`: telas
- `test/`: testes de unidade e de widget
