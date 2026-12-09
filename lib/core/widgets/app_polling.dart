import 'dart:async';

import 'package:flutter/widgets.dart';

/// Atualização periódica que só roda com o app em primeiro plano. Em segundo
/// plano para (economiza bateria e dados móveis); ao voltar, atualiza na hora
/// e retoma o intervalo. Chame [dispose] no `dispose` da tela.
class AppPolling {
  AppPolling({required this.interval, required this.onTick}) {
    _listener = AppLifecycleListener(onShow: _resume, onHide: _pause);
    _start();
  }

  final Duration interval;

  /// Pode devolver um Future: enquanto ele não termina, os próximos
  /// disparos são pulados, para as atualizações não se sobreporem.
  final FutureOr<void> Function() onTick;
  late final AppLifecycleListener _listener;
  Timer? _timer;
  bool _running = false;

  bool get active => _timer?.isActive ?? false;

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  Future<void> _tick() async {
    if (_running) return;
    _running = true;
    try {
      await onTick();
    } catch (_) {
      // A tela trata os próprios erros; aqui só não pode travar o intervalo.
    } finally {
      _running = false;
    }
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  void _resume() {
    if (active) return;
    _tick();
    _start();
  }

  void dispose() {
    _pause();
    _listener.dispose();
  }
}
