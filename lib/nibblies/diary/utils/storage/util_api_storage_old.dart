// import 'dart:convert';
// import 'package:http/http.dart' as http;

// /// Remote storage that talks to the NestJS Diary API:
// /// Controller base path: /diary
// class DiaryApiStorage {
//   /// 🔧 Set this to your server (http://localhost:3000 by default)
//   static const String baseUrl = 'http://87.106.13.111:8088';
//   static const String _resource = '/diary';

//   /// Deletes all entries (server-side) by fetching them and deleting one by one.
//   static Future<void> clearAllEntries() async {
//     final entries = await _fetchAll();
//     for (final e in entries) {
//       final id = e['id'] as String;
//       final uri = Uri.parse('$baseUrl$_resource/$id');
//       final res = await http.delete(uri);
//       _ensureOk(res, 'DELETE $uri');
//     }
//   }

//   /// Deletes the entry for the given [date] (if exists).
//   static Future<void> deleteDay(DateTime date) async {
//     final existing = await _findByDate(date);
//     if (existing == null) return;
//     final id = existing['id'] as String;
//     final uri = Uri.parse('$baseUrl$_resource/$id');
//     final res = await http.delete(uri);
//     _ensureOk(res, 'DELETE $uri');
//   }

//   /// Stores [data] for the given [date]. Upserts based on calendar day.
//   /// Normalized to: {date, note, rating, pictures, future_note}
//   static Future<void> storeDay(DateTime date, Map<String, dynamic> data) async {
//     final key = _dateKey(date);
//     final note = (data['note'] ?? '').toString();
//     final rating = data['rating'];
//     final futureNote = (data['future_note'] ?? '').toString();

//     // Upsert by date (find existing by same YYYY-MM-DD)
//     final existing = await _findByDate(date);

//     // Encode future_note into a tag "future:<text>"
//     final List<dynamic> baseTags =
//         (existing != null && existing['tags'] is List) ? List<dynamic>.from(existing['tags'] as List) : <dynamic>[];
//     final List<String> tags = baseTags.map((e) => e.toString()).where((t) => !t.startsWith('future:')).toList();
//     if (futureNote.trim().isNotEmpty) {
//       tags.add('future:$futureNote');
//     }

//     final payload = <String, dynamic>{
//       'entryDate': DateTime.utc(date.year, date.month, date.day).toUtc().toIso8601String(),
//       'title': '',              // not used by the app
//       'bodyMd': note,           // map "note" -> bodyMd
//       'tags': tags,             // includes the encoded future note
//       'rating': rating,         // may be null; server model allows null
//     };

//     if (existing == null) {
//       final uri = Uri.parse('$baseUrl$_resource');
//       final res = await http.post(
//         uri,
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode(payload),
//       );
//       _ensureOk(res, 'POST $uri');
//     } else {
//       final id = existing['id'] as String;
//       final uri = Uri.parse('$baseUrl$_resource/$id');
//       final res = await http.patch(
//         uri,
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode(payload),
//       );
//       _ensureOk(res, 'PATCH $uri');
//     }
//   }

//   /// Retrieves the object for the given [date] (returns null if not found)
//   /// Always returns: {date, note, rating, pictures, future_note} or null
//   static Future<Map<String, dynamic>?> retrieveDay(DateTime date) async {
//     final e = await _findByDate(date);
//     if (e == null) return null;
//     return _normalize(e);
//   }

//   /// Retrieves all objects for the given [month] and [year]
//   /// Returns normalized list: {date, note, rating, pictures, future_note}
//   static Future<List<Map<String, dynamic>>> retrieveMonth(int year, int month) async {
//     final all = await _fetchAll();
//     final result = <Map<String, dynamic>>[];
//     for (final e in all) {
//       final d = _parseServerDate(e['entryDate']);
//       if (d.year == year && d.month == month) {
//         result.add(_normalize(e));
//       }
//     }
//     // Sort by date asc to match typical calendar expectation
//     result.sort((a, b) => a['date'].compareTo(b['date']));
//     return result;
//     }

//   /// Retrieves all objects for the given [year]
//   /// Returns normalized list: {date, note, rating, pictures, future_note}
//   static Future<List<Map<String, dynamic>>> retrieveYear(int year) async {
//     final all = await _fetchAll();
//     final result = <Map<String, dynamic>>[];
//     for (final e in all) {
//       final d = _parseServerDate(e['entryDate']);
//       if (d.year == year) {
//         result.add(_normalize(e));
//       }
//     }
//     result.sort((a, b) => a['date'].compareTo(b['date']));
//     return result;
//   }

//   // --------------------
//   // Helpers
//   // --------------------

//   static Future<List<Map<String, dynamic>>> _fetchAll() async {
//     final uri = Uri.parse('$baseUrl$_resource');
//     final res = await http.get(uri);
//     _ensureOk(res, 'GET $uri');
//     final body = jsonDecode(res.body);
//     if (body is List) {
//       return body.map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map)).toList();
//     }
//     return <Map<String, dynamic>>[];
//   }

//   static Future<Map<String, dynamic>?> _findByDate(DateTime date) async {
//     final all = await _fetchAll();
//     final y = date.year;
//     final m = date.month;
//     final d = date.day;
//     for (final e in all) {
//       final dt = _parseServerDate(e['entryDate']);
//       if (dt.year == y && dt.month == m && dt.day == d) {
//         return e;
//       }
//     }
//     return null;
//   }

//   static DateTime _parseServerDate(dynamic value) {
//     if (value is String) {
//       // Expecting ISO string from Prisma/Nest (e.g., "2025-10-30T00:00:00.000Z")
//       return DateTime.tryParse(value)?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0);
//     }
//     if (value is int) {
//       // Fallback if timestamp sneaks in
//       return DateTime.fromMillisecondsSinceEpoch(value).toLocal();
//     }
//     return DateTime.fromMillisecondsSinceEpoch(0);
//   }

//   static Map<String, dynamic> _normalize(Map<String, dynamic> server) {
//     final dt = _parseServerDate(server['entryDate']);
//     final dateStr = _dateKey(dt);
//     final bodyMd = (server['bodyMd'] ?? '').toString();
//     final rating = server['rating'];
//     final List<dynamic> tagsDyn = (server['tags'] is List) ? server['tags'] as List : <dynamic>[];
//     final List<String> tags = tagsDyn.map((e) => e.toString()).toList();

//     // Decode future_note from tags
//     String futureNote = '';
//     for (final t in tags) {
//       if (t.startsWith('future:')) {
//         futureNote = t.substring('future:'.length);
//         break;
//       }
//     }

//     return <String, dynamic>{
//       'date': dateStr,
//       'note': bodyMd,
//       'rating': rating,
//       'pictures': <String>[],     // pictures disabled
//       'future_note': futureNote,
//     };
//   }

//   /// Formats date as 'YYYY-MM-DD'
//   static String _dateKey(DateTime date) =>
//       '${date.year.toString().padLeft(4, '0')}-'
//       '${date.month.toString().padLeft(2, '0')}-'
//       '${date.day.toString().padLeft(2, '0')}';

//   static void _ensureOk(http.Response res, String op) {
//     if (res.statusCode < 200 || res.statusCode >= 300) {
//       throw Exception('$op failed: ${res.statusCode} ${res.reasonPhrase}\n${res.body}');
//     }
//   }
// }
