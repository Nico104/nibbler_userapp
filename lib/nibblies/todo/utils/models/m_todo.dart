import 'dart:convert';

import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo_list.dart';

class Todo {
  final String id;
  final String? listId;
  final TodoList? list;
  final String text;
  final bool completed;
  final bool calEvent;
  final DateTime? dueAt;
  final int priority;
  final Map<String, dynamic> meta;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  Todo({
    required this.id,
    this.listId,
    this.list,
    required this.text,
    this.completed = false,
    this.calEvent = false,
    this.dueAt,
    this.priority = 0,
    this.meta = const {},
    DateTime? createdAt,
    this.updatedAt,
    this.deletedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory Todo.fromJson(Map<String, dynamic> json) {
    return Todo(
      id: json['id'],
      listId: json['listId'],
      list: json['list'] != null ? TodoList.fromJson(json['list']) : null,
      text: json['text'],
      completed: json['completed'] ?? false,
      calEvent: json['cal_event'] ?? false,
      dueAt: json['dueAt'] != null ? DateTime.parse(json['dueAt']) : null,
      priority: json['priority'] ?? 0,
      meta: json['meta'] != null
          ? (json['meta'] is String
              ? jsonDecode(json['meta'])
              : Map<String, dynamic>.from(json['meta']))
          : {},
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : null,
      deletedAt: json['deletedAt'] != null
          ? DateTime.parse(json['deletedAt'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'listId': listId,
      'list': list?.toJson(),
      'text': text,
      'completed': completed,
      'cal_event': calEvent,
      'dueAt': dueAt?.toIso8601String(),
      'priority': priority,
      'meta': jsonEncode(meta),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }
}
