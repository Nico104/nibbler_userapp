import 'package:nibbler_userapp/nibblies/diary/features/calendar/calendar.dart';
import 'package:nibbler_userapp/nibblies/diary/features/settings/setting_screen.dart';
import 'package:nibbler_userapp/nibblies/diary/features/pictures/pictures_screen.dart';
import 'package:nibbler_userapp/utils/utils_color/hex_color.dart';
import 'package:nibbler_userapp/utils/widgets/auto_save_info.dart';
import 'package:nibbler_userapp/utils/widgets/custom_textformfield.dart';
import 'package:nibbler_userapp/utils/widgets/loading_indicator.dart';
import 'package:nibbler_userapp/utils/widgets/day_rating.dart';
import 'package:nibbler_userapp/nibblies/diary/utils/storage/util_api_storage.dart';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:nibbler_userapp/nibblies/diary/features/widgets/future_note_button.dart';
import 'package:sizer/sizer.dart';

import 'dart:async';
import 'package:google_fonts/google_fonts.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  // Helper to format date as 'YYYY-MM-DD'
  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
  Future<Map<String, dynamic>> _loadToday() async {
    final today = DateTime.now();
    final entry = await DiaryApiStorage.retrieveDay(today);
    final initialData = {
      'date': _dateKey(today),
      'note': entry?.bodyMd ?? '',
      'rating': entry?.rating,
      // If you want to support future_note, extract from tags here if needed
      'future_note': '',
    };
    if (entry == null) {
      await DiaryApiStorage.storeDay(today, initialData);
    }
    return initialData;
  }

  void _openSettings(BuildContext context) {
    // TODO: Implement settings navigation
     Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => Settings()),
    );
  }

  void _openCalendar(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => CalendarPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _loadToday(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: CustomLoadingIndicatior());
        }
        final todayData = snapshot.data ?? {'note': '', 'mood': null};
        final String? futureNote = todayData['future_note'] is String && (todayData['future_note'] as String).trim().isNotEmpty
            ? todayData['future_note'] as String
            : null;
        return Scaffold(
          appBar: AppBar(
            leadingWidth: 35.w,
            leading: futureNote != null
                ? FutureNoteButton(futureNote: futureNote!)
                : null,
            title: Text(
              'Today',
              style: GoogleFonts.libreBaskerville(
                textStyle: Theme.of(context).appBarTheme.titleTextStyle,
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () => _openSettings(context),
                tooltip: 'Settings',
              ),
              IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () => _openCalendar(context),
                tooltip: 'Calendar',
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: 'Go to Pictures',
            onPressed: () {
              // Navigator.of(context).push(
              //   MaterialPageRoute(builder: (context) => const PicturesScreen()),
              // );
            },
            backgroundColor: Colors.white,
            elevation: 6,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            splashColor: Colors.black12,
            child: const Icon(Icons.photo_camera, color: Colors.black87, size: 28),
          ),
          body: GestureDetector(
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
            },
            child: _TodayContent(
              initialData: todayData,
            ),
          ),
        );
      },
    );
  }
}

class _TodayContent extends StatefulWidget {
  final Map<String, dynamic> initialData;

  const _TodayContent({required this.initialData});

  @override
  State<_TodayContent> createState() => _TodayContentState();
}

class _TodayContentState extends State<_TodayContent> {
  late Map<String, dynamic> _todayData;
  // Debounce timer for note saving
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _todayData = Map<String, dynamic>.from(widget.initialData);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onRatingSelected(int? rating) {
    setState(() {
      _todayData['rating'] = rating;
    });
    _saveTodayData();
  }

  void _onNoteChanged(String value) {
    _todayData['note'] = value;
    // Debounce saving to avoid writing on every keystroke
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _saveTodayData);
  }

  Future<void> _saveTodayData() async {
    final today = DateTime.now();
    final latestEntry = await DiaryApiStorage.retrieveDay(today);
    final latest = <String, dynamic>{};
    if (latestEntry != null) {
      latest['note'] = latestEntry.bodyMd;
      latest['rating'] = latestEntry.rating;
      // If you have tags/future_note logic, add here as needed
      latest['pictures'] = <String>[];
    }
    final merged = {
      ...latest,
      ..._todayData,
      'pictures': latest['pictures'] ?? <String>[],
    };
    await DiaryApiStorage.storeDay(today, merged);
    // print('Today data: $merged'); // Remove or keep as needed
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DayRatingBar(
          selectedRating: _todayData['rating'],
          onRatingSelected: _onRatingSelected,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CustomTextFormField(
              showSuffix: false,
              expands: true,
              labelText: 'Whats going on today?',
              initialValue: _todayData['note'] ?? '',
              onChanged: _onNoteChanged,
            ),
          ),
        ),
        // Padding(
        //   padding: const EdgeInsets.all(8.0),
        //   child: const AutoSaveInfo(),
        // ),
      ],
    );
  }
}