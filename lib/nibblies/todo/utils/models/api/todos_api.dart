import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:nibbler_userapp/nibblies/todo/utils/models/m_todo.dart';
import 'package:nibbler_userapp/utils/utils_general.dart';


class TodosApi {
  final http.Client _client;

  TodosApi({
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

  // GET /todos?listId=:listId
  Future<List<Todo>> getAll({String? listId}) async {
    final res = await _client.get(_u('/todos', {
      if (listId != null) 'listId': listId,
    }));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body) as List<dynamic>;
      return decoded.map((e) => Todo.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw _err(res);
  }

  // GET /todos/:id
  Future<Todo> getOne(String id) async {
    final res = await _client.get(_u('/todos/$id'));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return Todo.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // POST /todos
  // `data` should match your DTO; passing a Todo.toJson() is fine too.
  Future<Todo> create(Map<String, dynamic> data) async {
    final res = await _client.post(
      _u('/todos'),
      headers: _jsonHeaders,
      body: jsonEncode(data),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return Todo.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // PATCH /todos/:id
  Future<Todo> update(String id, Map<String, dynamic> data) async {
    final res = await _client.patch(
      _u('/todos/$id'),
      headers: _jsonHeaders,
      body: jsonEncode(data),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return Todo.fromJson(jsonDecode(res.body));
    }
    throw _err(res);
  }

  // DELETE /todos/:id  (soft by default; pass hardDelete=true for hard)
  Future<void> delete(String id, {bool hardDelete = false}) async {
    final res = await _client.delete(
      _u('/todos/$id', {if (hardDelete) 'hard': 'true'}),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw _err(res);
  }

  void close() => _client.close();
}
