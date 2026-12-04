import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../model/admin_history.dart';

/// Lista que a API entrega em páginas: guarda o que já veio, busca a próxima
/// página sob demanda e descarta respostas atrasadas quando um filtro muda no
/// meio da consulta.
class PagedList<T> extends ChangeNotifier {
  PagedList(this._fetch, {this.pageSize = 50});

  final Future<AdminPage<T>> Function(int page, int size) _fetch;
  final int pageSize;

  List<T> items = const [];
  bool loading = true;
  bool loadingMore = false;
  String? error;
  String? loadMoreError;
  int total = 0;
  int _page = 0;
  int _totalPages = 1;
  int _request = 0;
  bool _disposed = false;

  bool get hasMore => _page + 1 < _totalPages;

  /// Recomeça da primeira página (abertura, filtro novo, puxar para atualizar).
  Future<void> reload() async {
    final request = ++_request;
    loading = true;
    error = null;
    loadMoreError = null;
    _notify();
    try {
      final result = await _fetch(0, pageSize);
      if (request != _request) return;
      items = result.items;
      _page = 0;
      _totalPages = result.totalPages;
      total = result.totalElements;
    } catch (e) {
      if (request == _request) error = errorMessage(e);
    } finally {
      if (request == _request) {
        loading = false;
        _notify();
      }
    }
  }

  /// Traz a página seguinte; não faz nada se já está buscando ou se acabou.
  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore || loadMoreError != null) return;
    final request = _request;
    loadingMore = true;
    _notify();
    try {
      final result = await _fetch(_page + 1, pageSize);
      if (request != _request) return;
      items = [...items, ...result.items];
      _page = result.page;
      _totalPages = result.totalPages;
      total = result.totalElements;
    } catch (e) {
      if (request == _request) loadMoreError = errorMessage(e);
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  void retryMore() {
    loadMoreError = null;
    loadMore();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Rodapé de lista paginada: quantos itens estão na tela e o que falta.
/// O "Carregar mais" fica para quem não rola até o fim (teclado, leitor de
/// tela); rolar perto do fim já traz a próxima página.
class PagedListFooter extends StatelessWidget {
  const PagedListFooter({super.key, required this.list, required this.noun});

  final PagedList<Object?> list;

  /// Plural do que é listado, como em "Mostrando 50 de 120 [noun]".
  final String noun;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Center(
        child: Column(
          children: [
            Text(
              'Mostrando ${list.items.length} de ${list.total} $noun',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (list.loadingMore)
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (list.loadMoreError != null)
              TextButton.icon(
                onPressed: list.retryMore,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Falha ao carregar. Tentar de novo'),
              )
            else if (list.hasMore)
              OutlinedButton(
                onPressed: list.loadMore,
                child: const Text('Carregar mais'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pede a próxima página quando a rolagem chega perto do fim.
bool pagedScrollNotification(ScrollNotification n, PagedList<Object?> list) {
  if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) {
    list.loadMore();
  }
  return false;
}
