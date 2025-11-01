import 'package:flutter/material.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/api/todolist_api.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/api/todos_api.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo.dart';
import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo_list.dart';


class NewTodoScreen extends StatefulWidget {
  const NewTodoScreen({super.key, this.listId});

  /// If provided, preselects this list and uses it by default.
  final String? listId;

  @override
  State<NewTodoScreen> createState() => _NewTodoScreenState();
}

class _NewTodoScreenState extends State<NewTodoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _textCtrl = TextEditingController();
  final _priorityCtrl = TextEditingController(text: '0');

  bool _calEvent = false;
  DateTime? _dueAt;

  final _todosApi = TodosApi();
  final _listsApi = TodoListApi();

  late Future<List<TodoList>> _listsFuture;
  String? _selectedListId; // currently selected list
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _listsFuture = _loadLists();
  }

  Future<List<TodoList>> _loadLists() async {
    final lists = await _listsApi.getAll();
    // Preselect the incoming listId or keep current selection if still present
    if (_selectedListId == null) {
      _selectedListId = widget.listId ??
          (lists.isNotEmpty ? lists.first.id : null);
    } else {
      final stillExists = lists.any((l) => l.id == _selectedListId);
      if (!stillExists) {
        _selectedListId = lists.isNotEmpty ? lists.first.id : null;
      }
    }
    return lists;
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: DateTime(now.year + 5),
      initialDate: _dueAt ?? now,
    );
    if (picked != null) {
      setState(() => _dueAt = picked);
    }
  }

  Future<void> _createNewListDialog() async {
    final nameCtrl = TextEditingController();
    final created = await showDialog<TodoList?>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Create new list'),
          content: TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'List name',
              hintText: 'e.g. Work, Personal',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                try {
                  final tl = await _listsApi.create({'name': name});
                  if (ctx.mounted) Navigator.pop(ctx, tl);
                } catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Failed to create list: $e')),
                  );
                }
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );

    if (created != null) {
      setState(() {
        _selectedListId = created.id;
        _listsFuture = _loadLists(); // refresh dropdown entries
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('List "${created.name ?? created.id}" created')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final payload = <String, dynamic>{
        'text': _textCtrl.text.trim(),
        'priority': int.tryParse(_priorityCtrl.text.trim()) ?? 0,
        'cal_event': _calEvent,
        if (_dueAt != null)
          'dueAt': DateTime.utc(
            _dueAt!.year,
            _dueAt!.month,
            _dueAt!.day,
            _dueAt!.hour,
            _dueAt!.minute,
            _dueAt!.second,
            _dueAt!.millisecond,
            _dueAt!.microsecond,
          ).toIso8601String(),  // -> ends with 'Z'
        if (_selectedListId != null) 'listId': _selectedListId,
      };

      final created = await _todosApi.create(payload);

      if (!mounted) return;
      Navigator.of(context).pop<Todo>(created); // return created todo
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todo created')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _priorityCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('New Todo')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // --- List selector / creator ---
              FutureBuilder<List<TodoList>>(
                future: _listsFuture,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const ListTile(
                      title: Text('Loading lists…'),
                      trailing: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  if (snap.hasError) {
                    return ListTile(
                      title: const Text('Lists'),
                      subtitle: Text('Error: ${snap.error}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () =>
                            setState(() => _listsFuture = _loadLists()),
                      ),
                    );
                  }

                  final lists = snap.data ?? const <TodoList>[];
                  final items = <DropdownMenuItem<String>>[
                    for (final l in lists)
                      DropdownMenuItem(
                        value: l.id,
                        child: Text(l.name ?? l.id),
                      ),
                    const DropdownMenuItem(
                      value: '__create__',
                      child: Text('➕ Create new list…'),
                    ),
                  ];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _selectedListId != null &&
                                lists.any((l) => l.id == _selectedListId)
                            ? _selectedListId
                            : (lists.isNotEmpty ? lists.first.id : null),
                        items: items,
                        decoration: const InputDecoration(
                          labelText: 'List',
                        ),
                        onChanged: (val) async {
                          if (val == '__create__') {
                            await _createNewListDialog();
                          } else {
                            setState(() => _selectedListId = val);
                          }
                        },
                      ),
                      if (lists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              const Text('No lists yet.'),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: _createNewListDialog,
                                icon: const Icon(Icons.add),
                                label: const Text('Create one'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // --- Todo fields ---
              TextFormField(
                controller: _textCtrl,
                decoration: const InputDecoration(
                  labelText: 'Text',
                  hintText: 'What needs to be done?',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _priorityCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Priority',
                  helperText: 'Higher number = higher priority',
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Calendar event'),
                value: _calEvent,
                onChanged: (v) => setState(() => _calEvent = v),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Due date'),
                subtitle: Text(
                  _dueAt == null
                      ? 'Not set'
                      : MaterialLocalizations.of(context)
                          .formatMediumDate(_dueAt!),
                ),
                trailing: TextButton(
                  onPressed: _pickDueDate,
                  child: const Text('Pick'),
                ),
              ),

              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_saving ? 'Saving…' : 'Create'),
              ),

              if (_selectedListId != null) ...[
                const SizedBox(height: 12),
                Text(
                  'List ID: $_selectedListId',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
