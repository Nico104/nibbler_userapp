import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo_list.dart';
import 'package:nibbler_userapp/utils/utils_general.dart';


class TodoListApi {
  final http.Client _client;

  TodoListApi({
    http.Client? client,
  }) : _client = client ?? http.Client();

  Uri _u(String path, [Map<String, dynamic>? q]) =>
      Uri.parse('$baseUrlApi$path').replace(
        queryParameters: q?.map((k, v) => MapEntry(k, v?.toString())),
      );

  Map<String, String> get _jsonHeaders => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Exception _err(http.Response r) =>
      Exception('HTTP ${r.statusCode} ${r.reasonPhrase}: ${r.body}');

  // GET /todolist
  Future<List<TodoList>> getAll() async {
    final res = await _client.get(_u('/todolist'));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body) as List<dynamic>;
      return decoded
          .map((e) => TodoList.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw _err(res);
  }

  // GET /todolist/:id
  Future<TodoList> getOne(String id) async {
    final res = await _client.get(_u('/todolist/$id'));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return TodoList.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // POST /todolist
  Future<TodoList> create(Map<String, dynamic> data) async {
    final res = await _client.post(
      _u('/todolist'),
      headers: _jsonHeaders,
      body: jsonEncode(data),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return TodoList.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // PATCH /todolist/:id
  Future<TodoList> update(String id, Map<String, dynamic> data) async {
    final res = await _client.patch(
      _u('/todolist/$id'),
      headers: _jsonHeaders,
      body: jsonEncode(data),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return TodoList.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // DELETE /todolist/:id
  Future<void> delete(String id) async {
    final res = await _client.delete(_u('/todolist/$id'));
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw _err(res);
  }

  void close() => _client.close();
}
