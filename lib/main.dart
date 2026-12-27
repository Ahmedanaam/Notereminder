import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:google_fonts/google_fonts.dart';
import 'notification_api.dart';
import 'notes_home_page.dart';
import 'note_detail_page.dart';
import 'note.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    tz.initializeTimeZones();
    // Initialize NotificationApi, which handles permission requests internally
    await NotificationApi.init();
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.notification,
        Permission.scheduleExactAlarm,
      ].request();
      if (statuses[Permission.notification] != PermissionStatus.granted ||
          statuses[Permission.scheduleExactAlarm] != PermissionStatus.granted) {
        print('Berechtigungen fehlen: Notification: ${statuses[Permission.notification]}, Alarm: ${statuses[Permission.scheduleExactAlarm]}');
      }
      await Permission.ignoreBatteryOptimizations.request();
    }
  } catch (e) {
    print('Fehler bei der Initialisierung: $e');
  }
  runApp(const NotesApp());
}

class NotesApp extends StatelessWidget {
  const NotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Notes and Reminders',
      theme: ThemeData(
        primaryColor: const Color(0xFF1E2A5E),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        cardTheme: CardTheme(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.white,
        ),
        textTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).textTheme.copyWith(
            titleLarge: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF333333),
            ),
            bodyMedium: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF666666),
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF6F61),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 2,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: const Color(0xFFFF6F61),
          foregroundColor: Colors.white,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E2A5E),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: NotesHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}