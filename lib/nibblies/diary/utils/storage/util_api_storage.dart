
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:nibbler_userapp/nibblies/diary/utils/models/diary_entry.dart';
import 'package:nibbler_userapp/utils/utils_general.dart';


/// Remote storage that talks to the NestJS Diary API:
/// Controller base path: /diary
class DiaryApiStorage {
  /// 🔧 Set this to your server
  static const String _resource = '/diary';

  /// Deletes all entries (server-side) by fetching them and deleting one by one.
  static Future<void> clearAllEntries() async {
    final entries = await _fetchAll();
    for (final e in entries) {
      final uri = Uri.parse('$baseUrlApi$_resource/${e.id}');
      final res = await http.delete(uri);
      _ensureOk(res, 'DELETE $uri');
    }
  }

  /// Deletes the entry for the specific calendar [date] (if any).
  static Future<void> deleteDay(DateTime date) async {
    final existing = await _findByDate(date);
    if (existing == null) return;
    final uri = Uri.parse('$baseUrlApi$_resource/${existing.id}');
    final res = await http.delete(uri);
    _ensureOk(res, 'DELETE $uri');
  }

  /// Stores [data] for the given [date]. Upserts based on calendar day.
  /// Normalized to: {date, note, rating, pictures, future_note}
  ///
  /// This keeps the old signature but now uses the `DiaryEntry` model under the hood.
  static Future<void> storeDay(DateTime date, Map<String, dynamic> data) async {
    final key = _dateKey(date);
    final note = (data['note'] ?? '').toString();
    final rating = data['rating'];
    final futureNote = (data['future_note'] ?? '').toString();

    // Upsert by date (find existing by same YYYY-MM-DD)
    final existing = await _findByDate(date);

    // Encode future_note into a tag "future:<text>"
    final List<String> tags = <String>[];
    if (existing != null) {
      // keep all existing tags except previous future:*
      tags.addAll(existing.tags.where((t) => !t.startsWith('future:')));
    }
    if (futureNote.trim().isNotEmpty) {
      tags.add('future:$futureNote');
    }

    if (existing == null) {
      // Create
      final payload = DiaryEntry(
        id: '', // server will assign
        entryDate: DateTime.utc(date.year, date.month, date.day),
        title: null,
        bodyMd: note,
        tags: tags,
        rating: rating is int ? rating : (rating is num ? rating.toInt() : null),
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
      final uri = Uri.parse('$baseUrlApi$_resource');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload.toJson()..remove('id')),
      );
      _ensureOk(res, 'POST $uri');
    } else {
      // Update
      final payload = DiaryEntry(
        id: existing.id,
        entryDate: existing.entryDate,
        title: existing.title,
        bodyMd: note,
        tags: tags,
        rating: rating is int ? rating : (rating is num ? rating.toInt() : null),
        createdAt: existing.createdAt,
        updatedAt: DateTime.now().toUtc(),
      );
      final uri = Uri.parse('$baseUrlApi$_resource/${existing.id}');
      final res = await http.patch(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload.toJson()..remove('id')),
      );
      _ensureOk(res, 'PATCH $uri');
    }
  }

  /// Retrieves the object for the given [date] (returns null if not found)
  /// Always returns: {date, note, rating, pictures, future_note} or null
  static Future<DiaryEntry?> retrieveDay(DateTime date) async {
    final e = await _findByDate(date);
    return e;
  }

  /// Retrieves all objects for the given [month] and [year]
  /// Returns normalized list: {date, note, rating, pictures, future_note}
  static Future<List<DiaryEntry>> retrieveMonth(int year, int month) async {
    final list = await _fetchBy(year: year, month: month);
    list.sort((a, b) => a.entryDate.compareTo(b.entryDate));
    return list;
  }

  /// Retrieves all objects for the given [year]
  /// Returns normalized list: {date, note, rating, pictures, future_note}
  static Future<List<DiaryEntry>> retrieveYear(int year) async {
    final list = await _fetchBy(year: year);
    list.sort((a, b) => a.entryDate.compareTo(b.entryDate));
    return list;
  }

  // --------------------
  // Helpers
  // --------------------

  /// Fetches ALL entries using GET /diary
  static Future<List<DiaryEntry>> _fetchAll() async {
    final uri = Uri.parse('$baseUrlApi$_resource');
    final res = await http.get(uri);
    _ensureOk(res, 'GET $uri');
    final body = jsonDecode(res.body);
    if (body is List) {
      return body
          .whereType<Map>()
          .map((e) => DiaryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return <DiaryEntry>[];
  }

  /// Fetches entries using server-side filters.
  /// - /diary?year=YYYY
  /// - /diary?year=YYYY&month=MM
  /// - /diary?year=YYYY&month=MM&day=DD
  static Future<List<DiaryEntry>> _fetchBy({required int year, int? month, int? day}) async {
    final query = <String, String>{'year': '$year'};
    if (month != null) query['month'] = '$month';
    if (day != null) query['day'] = '$day';
    final uri = Uri.parse('$baseUrlApi$_resource').replace(queryParameters: query);
    final res = await http.get(uri);
    _ensureOk(res, 'GET $uri');
    final body = jsonDecode(res.body);
    if (body is List) {
      return body
          .whereType<Map>()
          .map((e) => DiaryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return <DiaryEntry>[];
  }

  static Future<DiaryEntry?> _findByDate(DateTime date) async {
    final list = await _fetchBy(year: date.year, month: date.month, day: date.day);
    if (list.isEmpty) return null;
    // If multiple are ever returned for the same date, choose the first
    return list.first;
  }



  /// Formats date as 'YYYY-MM-DD'
  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static void _ensureOk(http.Response res, String op) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('$op failed: ${res.statusCode} ${res.reasonPhrase}\n${res.body}');
    }
  }
}
