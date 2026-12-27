import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custum_toggle_switch.dart';
import 'note.dart';
import 'note_detail_page.dart';
import 'notification_api.dart';
import 'package:timezone/timezone.dart' as tz;

class NotesHomePage extends StatefulWidget {
  const NotesHomePage({super.key});

  @override
  NotesHomePageState createState() => NotesHomePageState();
}

class NotesHomePageState extends State<NotesHomePage> {
  List<Note> notes = [];
  bool sortByDateActive = false;
  bool sortByTitleActive = false;
  String activeSort = 'date';

  @override
  void initState() {
    super.initState();
    _loadNotes();
    // Listen to notification interactions
    NotificationApi.onNotifications.listen((notificationData) {
      final payload = notificationData['payload'];
      final actionId = notificationData['actionId'];
      if (payload != null && (actionId == 'id_Open' || actionId == 'tap')) {
        if (payload.startsWith('note_')) {
          final noteIdStr = payload.substring(5);
          final noteId = int.tryParse(noteIdStr);
          if (noteId != null && noteId >= 0 && noteId < notes.length) {
            _navigateToNoteDetail(noteId);
          }
        }
      }
    });
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final String? notesString = prefs.getString('notes');
    if (notesString != null) {
      try {
        final List<dynamic> notesJson = jsonDecode(notesString);
        setState(() {
          notes = notesJson.asMap().entries.map((entry) {
            final json = entry.value;
            return Note(
              id: entry.key,
              title: json['title'] ?? 'Untitled',
              content: json['content'] ?? '',
              dateTime: json['dateTime'] != null ? DateTime.tryParse(json['dateTime']) : null,
              lastEdited: DateTime.tryParse(json['lastEdited']) ?? DateTime.now(),
            );
          }).toList();
          _sortByDate();
          _rescheduleNotifications();
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler beim Laden der Notizen: $e')),
        );
      }
    }
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'notes', jsonEncode(notes.map((note) => note.toJson()).toList()));
  }

  void _addNote() {
    setState(() {
      final newNote = Note(
        id: notes.length,
        title: 'New Note',
        content: '',
        lastEdited: DateTime.now(),
      );
      notes.add(newNote);
    });
    _saveNotes();
  }

  void _deleteNote(int id) {
    setState(() {
      NotificationApi.cancel(id);
      notes.removeWhere((note) => note.id == id);
      for (int i = 0; i < notes.length; i++) {
        notes[i] = Note(
          id: i,
          title: notes[i].title,
          content: notes[i].content,
          dateTime: notes[i].dateTime,
          lastEdited: notes[i].lastEdited,
        );
      }
    });
    _saveNotes();
    _rescheduleNotifications();
  }

  void _rescheduleNotifications() async {
    for (var note in notes) {
      await _scheduleNotification(note);
    }
  }

  Future<void> _scheduleNotification(Note note) async {
    try {
      if (note.dateTime != null) {
        final now = DateTime.now();
        print('Scheduling notification for note ${note.id} - Raw dateTime: ${note.dateTime!.toIso8601String()}, now: ${now.toIso8601String()}');
        if (note.dateTime!.isBefore(now)) {
          NotificationApi.cancel(note.id);
          print('Date is in past, cancelling notification for note ${note.id}.');
          return;
        }
        // Use explicit timezone (Europe/Berlin for CEST)
        final location = tz.getLocation('Europe/Berlin');
        final scheduledDate = tz.TZDateTime.from(note.dateTime!, location);
        print('Converted scheduled date (Europe/Berlin): ${scheduledDate.toIso8601String()}');
        await NotificationApi.showScheduledNotification(
          id: note.id,
          title: note.title.isNotEmpty ? note.title : 'Reminder',
          body: note.content.isNotEmpty ? note.content : 'Reminder for ${note.title}',
          payload: 'note_${note.id}',
          scheduledDate: scheduledDate,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Benachrichtigung für ${DateFormat('dd.MM.yyyy HH:mm').format(note.dateTime!)} geplant')),
        );
      } else {
        NotificationApi.cancel(note.id);
        print('No date set for note ${note.id}, notification cancelled.');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler beim Planen der Benachrichtigung für Notiz ${note.id}: $e')),
      );
      print('Exception in _scheduleNotification for note ${note.id}: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  void _navigateToNoteDetail(int noteId) {
    if (noteId >= 0 && noteId < notes.length) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => NoteDetailPage(
            note: Note(
              id: noteId,
              title: notes[noteId].title,
              content: notes[noteId].content,
              dateTime: notes[noteId].dateTime,
              lastEdited: notes[noteId].lastEdited,
            ),
            onSave: (updatedNote) {
              setState(() {
                if (noteId < notes.length) {
                  NotificationApi.cancel(notes[noteId].id);
                  notes[noteId] = Note(
                    id: noteId,
                    title: updatedNote.title,
                    content: updatedNote.content,
                    dateTime: updatedNote.dateTime,
                    lastEdited: updatedNote.lastEdited,
                  );
                  _scheduleNotification(notes[noteId]);
                }
              });
              _saveNotes();
            },
            onDelete: () => _deleteNote(noteId),
          ),
        ),
      );
    }
  }

  void _sortByDate() {
    setState(() {
      notes.sort((a, b) => sortByDateActive
          ? b.lastEdited.compareTo(a.lastEdited)
          : a.lastEdited.compareTo(b.lastEdited));
      for (int i = 0; i < notes.length; i++) {
        notes[i] = Note(
          id: i,
          title: notes[i].title,
          content: notes[i].content,
          dateTime: notes[i].dateTime,
          lastEdited: notes[i].lastEdited,
        );
      }
    });
    _rescheduleNotifications();
  }

  void _sortByTitle() {
    setState(() {
      notes.sort((a, b) => sortByTitleActive
          ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
          : b.title.toLowerCase().compareTo(a.title.toLowerCase()));
      for (int i = 0; i < notes.length; i++) {
        notes[i] = Note(
          id: i,
          title: notes[i].title,
          content: notes[i].content,
          dateTime: notes[i].dateTime,
          lastEdited: notes[i].lastEdited,
        );
      }
    });
    _rescheduleNotifications();
  }

  void _toggleSortByDate(bool value) {
    setState(() {
      sortByDateActive = value;
      if (value) {
        activeSort = 'date';
        sortByTitleActive = false;
        _sortByDate();
      } else if (activeSort == 'date') {
        sortByDateActive = false;
        _sortByDate();
      }
      if (!sortByDateActive && !sortByTitleActive) {
        activeSort = 'date';
        sortByDateActive = false;
        _sortByDate();
      }
    });
  }

  void _toggleSortByTitle(bool value) {
    setState(() {
      sortByTitleActive = value;
      if (value) {
        activeSort = 'title';
        sortByDateActive = false;
        _sortByTitle();
      } else if (activeSort == 'title') {
        sortByTitleActive = false;
        _sortByTitle();
      }
      if (!sortByDateActive && !sortByTitleActive) {
        activeSort = 'date';
        sortByDateActive = false;
        _sortByDate();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Notes & Reminders',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF1E2A5E),
        elevation: 2,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.white),
            onPressed: _rescheduleNotifications,
            tooltip: 'Reschedule All Notifications',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFFF5F7FA),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Sort by Date',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CustomToggleSwitch(
                      value: sortByDateActive,
                      onChanged: _toggleSortByDate,
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      'Sort by Title',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CustomToggleSwitch(
                      value: sortByTitleActive,
                      onChanged: _toggleSortByTitle,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: notes.isEmpty
                ? Center(
              child: Text(
                'No notes yet. Add a new note!',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF666666),
                ),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notes.length,
              itemBuilder: (context, index) {
                final note = notes[index];
                return Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    title: Text(
                      note.title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF333333),
                      ),
                    ),
                    subtitle: Text(
                      note.dateTime != null
                          ? DateFormat('dd.MM.yyyy HH:mm')
                          .format(note.dateTime!)
                          : 'No date set',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF666666),
                      ),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: const Color(0xFF666666),
                    ),
                    onTap: () {
                      _navigateToNoteDetail(index);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(

        onPressed: _addNote,
        backgroundColor: const Color(0xFFFF6F61),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.add, color: Colors.white, size: 28),
        tooltip: 'Add Note',
        elevation: 4,
        hoverElevation: 8,
      ),
      backgroundColor: const Color(0xFFF5F7FA),
    );
  }
}