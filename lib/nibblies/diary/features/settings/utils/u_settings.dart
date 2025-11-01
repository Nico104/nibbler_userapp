
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:nibbler_userapp/nibblies/diary/utils/storage/util_api_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:convert';
import 'package:nibbler_userapp/nibblies/diary/utils/models/diary_entry.dart';

/// Exports entries with a note or rating to CSV for a selected period.
/// Prompts the user to pick a date range, then saves the CSV to device storage.
Future<void> exportEntriesToCsv(BuildContext context) async {
  // 1. Get all entries
  final allEntries = <DiaryEntry>[];
  int minYear = DateTime.now().year, maxYear = DateTime.now().year;
  int minMonth = DateTime.now().month, maxMonth = DateTime.now().month;

  // Find earliest and latest entry
  for (int year = 2020; year <= DateTime.now().year; year++) {
    final yearEntries = await DiaryApiStorage.retrieveYear(year);
    for (final entry in yearEntries) {
      if ((entry.bodyMd).trim().isNotEmpty || entry.rating != null) {
        allEntries.add(entry);
        final date = entry.entryDate;
        if (date.year < minYear || (date.year == minYear && date.month < minMonth)) {
          minYear = date.year;
          minMonth = date.month;
        }
        if (date.year > maxYear || (date.year == maxYear && date.month > maxMonth)) {
          maxYear = date.year;
          maxMonth = date.month;
        }
      }
    }
  }
  if (allEntries.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No entries to export.')));
    return;
  }

  // 2. Ask user for date range
  // Use showDateRangePicker in a separate microtask to avoid context async issues
  DateTimeRange? picked;
  await Future.delayed(Duration.zero);
  picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(minYear, minMonth),
    lastDate: DateTime(maxYear, maxMonth, 31),
    initialDateRange: DateTimeRange(
      start: DateTime(minYear, minMonth),
      end: DateTime(maxYear, maxMonth, 31),
    ),
  );
  if (picked == null) return;

  // 3. Filter entries in range
  final filtered = allEntries.where((e) {
    final d = e.entryDate;
    return !d.isBefore(picked!.start) && !d.isAfter(picked.end);
  }).toList();

  // 4. Convert to CSV
  final rows = <List<String>>[
    ['Date', 'Note', 'Rating'],
    ...filtered.map((e) => [
      e.entryDate.toIso8601String().substring(0, 10),
      e.bodyMd,
      e.rating?.toString() ?? ''
    ])
  ];
  final csv = const ListToCsvConverter().convert(rows);

  // 5. Save to file
  final dir = await getExternalStorageDirectory();
  final file = File('${dir!.path}/nibbler_userapp_export_${DateTime.now().millisecondsSinceEpoch}.csv');
  await file.writeAsString(csv);

  // 6. Notify user
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Exported ${filtered.length} entries to ${file.path}')),
  );
}

/// Exports entries with a note or rating to CSV for a selected period.
/// Prompts the user to pick a date range, then lets the user choose where to save the CSV.
Future<void> exportEntriesToCsvWithPicker(BuildContext context) async {
  // 1. Get all entries
  final allEntries = <DiaryEntry>[];
  int minYear = DateTime.now().year, maxYear = DateTime.now().year;
  int minMonth = DateTime.now().month, maxMonth = DateTime.now().month;

  for (int year = 2020; year <= DateTime.now().year; year++) {
    final yearEntries = await DiaryApiStorage.retrieveYear(year);
    if (!context.mounted) return;
    for (final entry in yearEntries) {
      if ((entry.bodyMd).trim().isNotEmpty || entry.rating != null) {
        allEntries.add(entry);
        final date = entry.entryDate;
        if (date.year < minYear || (date.year == minYear && date.month < minMonth)) {
          minYear = date.year;
          minMonth = date.month;
        }
        if (date.year > maxYear || (date.year == maxYear && date.month > maxMonth)) {
          maxYear = date.year;
          maxMonth = date.month;
        }
      }
    }
  }
  if (!context.mounted) return;
  if (allEntries.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No entries to export.')));
    return;
  }

  await Future.delayed(Duration.zero);
  if (!context.mounted) return;
  DateTimeRange? picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(minYear, minMonth),
    lastDate: DateTime(maxYear, maxMonth, 31),
    initialDateRange: DateTimeRange(
      start: DateTime(minYear, minMonth),
      end: DateTime(maxYear, maxMonth, 31),
    ),
  );
  if (!context.mounted) return;
  if (picked == null) return;

  final filtered = allEntries.where((e) {
    final d = e.entryDate;
    return !d.isBefore(picked.start) && !d.isAfter(picked.end);
  }).toList();

  final rows = <List<String>>[
    ['Date', 'Note', 'Rating'],
    ...filtered.map((e) => [
      e.entryDate.toIso8601String().substring(0, 10),
      e.bodyMd,
      e.rating?.toString() ?? ''
    ])
  ];
  final csv = const ListToCsvConverter().convert(rows);

  // 5. Save to file (always to app directory for sharing)
  final dir = await getApplicationDocumentsDirectory();
  // Format start and end dates as yyyyMMdd
  String formatDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
  final startStr = formatDate(picked.start);
  final endStr = formatDate(picked.end);
  final filename = 'nibbler_userapp_${startStr}_$endStr.csv';
  final file = File('${dir.path}/$filename');
  await file.writeAsString(csv);

  if (!context.mounted) return;
  // 6. Open share dialog
  await Share.shareXFiles([XFile(file.path)], text: 'nibbler_userapp export CSV');

  // 7. Optionally, show a snackbar after sharing
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Exported ${filtered.length} entries. Share completed or cancelled.')),
  );
}

Future<void> importEntriesFromCsv(BuildContext context) async {
  // 1) Let the user pick a CSV file
  final picked = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['csv'],
    withData: true, // safer for web/desktop; falls back to path for mobile
  );

  if (picked == null || (picked.files.isEmpty)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file selected.')),
      );
    }
    return;
  }

  // 2) Read file contents (bytes -> utf8 string) and strip BOM if present
  String csvString;
  if (picked.files.single.bytes != null) {
    csvString = utf8.decode(picked.files.single.bytes!);
  } else if (picked.files.single.path != null) {
    csvString = await File(picked.files.single.path!).readAsString();
  } else {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected file.')),
      );
    }
    return;
  }
  if (csvString.isNotEmpty && csvString.codeUnitAt(0) == 0xFEFF) {
    csvString = csvString.substring(1); // strip UTF-8 BOM
  }

  // 3) Parse CSV (handles quoted multi-line fields by default)
  final rows = const CsvToListConverter().convert(csvString);
  if (rows.isEmpty || rows.first.length < 2) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid or empty CSV.')),
      );
    }
    return;
  }

  // 4) Validate header (case-insensitive: Date, Note, Rating)
  final header = rows.first.map((e) => e.toString().trim().toLowerCase()).toList();
  final dateIdx = header.indexOf('date');
  final noteIdx = header.indexOf('note');
  final ratingIdx = header.indexOf('rating');
  if (dateIdx == -1 || noteIdx == -1 || ratingIdx == -1) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Header must be: Date, Note, Rating")),
      );
    }
    return;
  }

  // 5) Import
  int imported = 0, skipped = 0, failed = 0;
  for (final row in rows.skip(1)) {
    if (row.isEmpty) { skipped++; continue; }

    final dateStr = (dateIdx < row.length ? row[dateIdx] : '').toString().trim();
    final noteStr = (noteIdx < row.length ? row[noteIdx] : '').toString();
    final ratingRaw = (ratingIdx < row.length ? row[ratingIdx] : null);

    if (dateStr.length != 10) { skipped++; continue; }

    final dt = DateTime.tryParse(dateStr); // expects YYYY-MM-DD
    if (dt == null) { skipped++; continue; }

    // rating: allow blank -> null; otherwise parse to int
    int? rating;
    if (ratingRaw != null && ratingRaw.toString().trim().isNotEmpty) {
      rating = int.tryParse(ratingRaw.toString().trim());
    }

    final data = <String, dynamic>{
      'note': noteStr,
      'rating': rating,
      'future_note': '', // pictures disabled; future_note empty
    };

    try {
      await DiaryApiStorage.storeDay(dt, data);
      imported++;
    } catch (e) {
      // Optional: log to console for debugging
      // debugPrint('Failed to import $dateStr: $e');
      failed++;
    }
  }

  if (context.mounted) {
    final msg = 'Imported: $imported  •  Skipped: $skipped  •  Failed: $failed';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

/// Imports entries from a CSV file. Overwrites entries for dates already present.
Future<void> importEntriesFromCsvOld(BuildContext context) async {
  // 1. Let user pick a CSV file
  // Expected CSV format:
  //   Date,Note,Rating
  //   2025-06-29,Some note,5
  //   2025-06-30,,3
  //   ...
  // The first row must be the header: Date,Note,Rating (case-insensitive, order required)
  // Date must be in YYYY-MM-DD format. Rating is optional and can be blank or integer.
  FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['csv'],
  );
  if (result == null || result.files.single.path == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file selected.')),
      );
    }
    return;
  }
  final file = File(result.files.single.path!);
  final csvString = await file.readAsString();
  final rows = const CsvToListConverter().convert(csvString, eol: '\n');
  if (rows.isEmpty || rows.first.length < 3) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid or empty CSV file.')),
      );
    }
    return;
  }
  // 2. Parse and import
  int imported = 0;
  for (int i = 1; i < rows.length; i++) {
    final row = rows[i];
    if (row.length < 3) continue;
    final date = row[0]?.toString();
    final note = row[1]?.toString() ?? '';
    final rating = row[2] is int ? row[2] : int.tryParse(row[2]?.toString() ?? '');
    if (date == null || date.length != 10) continue;
    final entry = {'date': date, 'note': note, 'rating': rating};
    // Overwrite entry for this date
    final parts = date.split('-');
    if (parts.length == 3) {
      final dt = DateTime.tryParse(date);
      if (dt != null) {
        await DiaryApiStorage.storeDay(dt, entry);
        imported++;
      }
    }
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported $imported entries from CSV.')),
    );
  }
}
