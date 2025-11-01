import 'dart:convert';

import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo.dart';

class TodoList {
  final String id;
  final String? name;
  final List<Todo> todos;

  TodoList({
    required this.id,
    this.name,
    this.todos = const [],
  });

  factory TodoList.fromJson(Map<String, dynamic> json) {
    return TodoList(
      id: json['id'],
      name: json['name'],
      todos: (json['todos'] as List<dynamic>?)
              ?.map((e) => Todo.fromJson(e))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'todos': todos.map((e) => e.toJson()).toList(),
    };
  }
}