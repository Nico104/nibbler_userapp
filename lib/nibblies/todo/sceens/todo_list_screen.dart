import 'package:flutter/material.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/api/todos_api.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo.dart';

import 'new_todo_screen.dart';

/// A grouped Todo list view.
///
/// Renders in this exact order:
///  1) Todos **without** a list (no section header; rendered exactly like now)
///  2) For every list that has at least one todo: the **list name** (plain text, not in boxes)
///     followed by that list's todos.
class TodoListScreen extends StatefulWidget {
  const TodoListScreen({super.key});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  final _api = TodosApi();

  bool _loading = false;
  String? _error;
  List<Todo> _todos = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _api.getAll(); // expected to return List<Todo>
      setState(() {
        _todos = items;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleComplete(Todo t, bool? value) async {
    try {
      await _api.update(
        t.id,
        {'completed': value ?? false},
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    }
  }

  Future<void> _delete(Todo t, {bool hard = false}) async {
    try {
      await _api.delete(t.id, hardDelete: hard);
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  void _openCreate() async {
    final created = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewTodoScreen()),
    );
    if (!mounted) return;
    if (created != null) {
      await _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todo created')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Todos (grouped by list)'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: _buildBody(theme),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading && _todos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Error: $_error'),
          ),
        ],
      );
    }

    if (_todos.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 40),
          Center(child: Text('No todos yet')),
        ],
      );
    }

    print("todos" + _todos.first.list.toString());

    // Split into: without list, and grouped by list name
    final withoutList = _todos.where((t) => (t.listId == null && t.list == null)).toList();

    // Group the remaining todos by list id, but we will display the **name**.
    final Map<String, List<Todo>> byListId = {};
    for (final t in _todos) {
      final hasList = t.listId != null || t.list != null;
      if (!hasList) continue; // handled by withoutList
      final key = t.listId ?? t.list!.id;
      byListId.putIfAbsent(key, () => []).add(t);
    }

    // Sort lists by display name (null-safe)
    final listEntries = byListId.entries.toList()
      ..sort((a, b) {
        String nameA = _safeListName(a.value.first);
        String nameB = _safeListName(b.value.first);
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });

    // Build a flat list of widgets: first all without-list todos, then for each
    // list: header (plain text) + todos
    final widgets = <Widget>[];

    // 1) Todos without list — rendered like the current list, no header
    if (withoutList.isNotEmpty) {
      for (final t in withoutList) {
        widgets.add(_TodoRow(
          todo: t,
          onToggle: (v) => _toggleComplete(t, v),
          onDelete: () => _delete(t),
          onHardDelete: () => _delete(t, hard: true),
        ));
        // widgets.add(const Divider(height: 0));
      }

      // Add a subtle gap before the next section
      // widgets.add(const SizedBox(height: 12));
    }

    // 2) For each list: name (PLAIN TEXT) then its todos
    for (final entry in listEntries) {
      final todos = entry.value;
      if (todos.isEmpty) continue;
      final listName = _safeListName(todos.first);

      // Plain text header (NOT inside cards/boxes)
      widgets.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          listName,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ));

      for (final t in todos) {
        widgets.add(_TodoRow(
          todo: t,
          onToggle: (v) => _toggleComplete(t, v),
          onDelete: () => _delete(t),
          onHardDelete: () => _delete(t, hard: true),
        ));
        // widgets.add(const Divider(height: 0));
      }
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: widgets,
    );
  }

  String _safeListName(Todo t) {
    print(t.list);
    final fromEmbedded = t.list?.name?.trim();
    if (fromEmbedded != null && fromEmbedded.isNotEmpty) return fromEmbedded;
    // return 'List ${t.listId ?? t.list?.id ?? '#'}';
    return "unnamed";
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({
    required this.todo,
    required this.onToggle,
    required this.onDelete,
    required this.onHardDelete,
  });

  final Todo todo;
  final ValueChanged<bool?> onToggle;
  final VoidCallback onDelete;
  final VoidCallback onHardDelete;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(todo.id),
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      secondaryBackground: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete_forever, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        final hard = direction == DismissDirection.endToStart;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(hard ? 'Delete permanently?' : 'Delete todo?'),
            content: Text(hard
                ? 'This will permanently delete the todo.'
                : 'This will move the todo to trash (if supported).'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok != true) return false;
        // The parent handles deletion after dismiss animation.
        if (hard) onHardDelete(); else onDelete();
        return true;
      },
      child: CheckboxListTile(
        value: todo.completed,
        onChanged: onToggle,
        title: Text(todo.text),
        subtitle: _buildSubtitle(context),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }

  Widget? _buildSubtitle(BuildContext context) {
    final due = todo.dueAt;
    final listName = todo.list?.name;
    final isEvent = todo.calEvent; // Explicitly check for true to handle null

    final parts = <String>[];
    if (isEvent) {
      parts.add('📅 Event');
    }
    if (due != null) {
      parts.add('due: ${_fmtDate(due)}');
    }
    if (listName != null && listName.trim().isNotEmpty) {
      parts.add(listName.trim());
    }

    if (parts.isEmpty) return null;
    return Text(parts.join(' • '));
  }

  String _fmtDate(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $hh:$mm';
  }
}
