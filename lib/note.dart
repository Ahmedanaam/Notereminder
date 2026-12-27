import 'dart:convert';

class Note {
  final int id;
  String title;
  String content;
  DateTime? dateTime;
  DateTime lastEdited;

  Note({
    required this.id,
    required this.title,
    required this.content,
    this.dateTime,
    required this.lastEdited,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'dateTime': dateTime?.toIso8601String(),
    'lastEdited': lastEdited.toIso8601String(),
  };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'],
    title: json['title'],
    content: json['content'],
    dateTime: json['dateTime'] != null ? DateTime.parse(json['dateTime']) : null,
    lastEdited: DateTime.parse(json['lastEdited']),
  );
}