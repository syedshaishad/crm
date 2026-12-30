import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'api_list.dart';

/// Configuration for one module register (leads, projects, payments...).
class RegisterSpec<T> {
  final String title;
  final String path;
  final String searchHint;
  final String emptyText;

  /// Query parameter used by the filter chips (e.g. "stage"), if any.
  final String filterParam;
  final List<String> filterValues;
  final T Function(JsonMap) fromJson;
  final Widget Function(BuildContext, T) tileBuilder;

  /// Pushed by the register's + button; the list reloads when it pops true.
  final Widget Function()? createForm;

  const RegisterSpec({
    required this.title,
    required this.path,
    required this.fromJson,
    required this.tileBuilder,
    required this.emptyText,
    this.searchHint = 'Search',
    this.filterParam = '',
    this.filterValues = const [],
    this.createForm,
  });
}

/// A full module register: search box, optional filter chips and a paged list.
class RegisterScreen<T> extends StatefulWidget {
  final RegisterSpec<T> spec;

  /// External reload signal (e.g. a detail screen deleted its record).
  final int refreshToken;

  const RegisterScreen({super.key, required this.spec, this.refreshToken = 0});

  @override
  State<RegisterScreen<T>> createState() => _RegisterScreenState<T>();
}

class _RegisterScreenState<T> extends State<RegisterScreen<T>> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  String _filter = '';
  int _refresh = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return Scaffold(
      appBar: AppBar(title: Text(spec.title)),
      floatingActionButton: spec.createForm == null
          ? null
          : FloatingActionButton(
              onPressed: () async {
                final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => spec.createForm!()));
                if (saved == true && mounted) setState(() => _refresh++);
              },
              child: const Icon(Icons.add),
            ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: spec.searchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        setState(() => _q = '');
                      },
                    ),
            ),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) setState(() => _q = v.trim());
              });
            },
          ),
        ),
        if (spec.filterValues.isNotEmpty)
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: spec.filterValues.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final value = i == 0 ? '' : spec.filterValues[i - 1];
                return ChoiceChip(
                  label: Text(value.isEmpty ? 'All' : value.replaceAll('_', ' ')),
                  selected: _filter == value,
                  onSelected: (_) => setState(() => _filter = value),
                );
              },
            ),
          ),
        Expanded(
          child: ApiList<T>(
            path: spec.path,
            query: {
              if (_q.isNotEmpty) 'q': _q,
              if (_filter.isNotEmpty && spec.filterParam.isNotEmpty) spec.filterParam: _filter,
            },
            fromJson: spec.fromJson,
            itemBuilder: spec.tileBuilder,
            emptyText: spec.emptyText,
            refreshToken: _refresh + widget.refreshToken,
          ),
        ),
      ]),
    );
  }
}
