import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/session.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Paged list backed by a Laravel resource collection endpoint
/// (`{data: [...], meta: {...}}`). Handles load, refresh, error and
/// "load more"; the parent owns filters via [query].
class ApiList<T> extends StatefulWidget {
  final String path;
  final Map<String, String> query;
  final T Function(JsonMap) fromJson;
  final Widget Function(BuildContext, T) itemBuilder;
  final String emptyText;
  final int perPage;

  /// Bump to force a reload (e.g. after a create form saves).
  final int refreshToken;

  const ApiList({
    super.key,
    required this.path,
    required this.fromJson,
    required this.itemBuilder,
    required this.emptyText,
    this.query = const {},
    this.perPage = 30,
    this.refreshToken = 0,
  });

  @override
  State<ApiList<T>> createState() => _ApiListState<T>();
}

class _ApiListState<T> extends State<ApiList<T>> {
  final List<T> _items = [];
  int _page = 1;
  int _lastPage = 1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _stale = false;
  CoreError? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant ApiList<T> old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || !mapEquals(old.query, widget.query) || old.refreshToken != widget.refreshToken) {
      _load(reset: true);
    }
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _items.clear();
        _page = 1;
      });
    } else {
      setState(() => _loadingMore = true);
    }
    final params = <String, String>{
      ...widget.query,
      'page': '${reset ? 1 : _page + 1}',
      'per_page': '${widget.perPage}',
    };
    final qs = params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&');
    final res = await AppScope.read(context).get('${widget.path}?$qs');
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadingMore = false;
      if (!res.ok) {
        _error = res.error;
        return;
      }
      final page = ApiPage.fromJson((res.data as JsonMap?) ?? const {}, widget.fromJson);
      _stale = res.stale;
      _items.addAll(page.items);
      _page = page.currentPage;
      _lastPage = page.lastPage;
      _total = page.total;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _items.isEmpty) return const LoadingList();
    if (_error != null && _items.isEmpty) {
      return ErrorBanner(message: coreErrorMessage(_error), onRetry: () => _load(reset: true));
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [const SizedBox(height: 120), EmptyState(message: widget.emptyText)]),
      );
    }

    final canLoadMore = _page < _lastPage;
    return Column(children: [
      if (_stale) const StaleBanner(),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _items.length + (canLoadMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox.shrink(),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: _loadingMore
                  ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2)))
                  : OutlinedButton(onPressed: () => _load(reset: false), child: Text('Load more (${_total - _items.length} left)')),
            );
          }
          return widget.itemBuilder(context, _items[i]);
        },
          ),
        ),
      ),
    ]);
  }
}
