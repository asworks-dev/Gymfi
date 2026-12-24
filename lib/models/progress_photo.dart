// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

class ProgressPhoto {
  const ProgressPhoto({
    required this.id,
    required this.date,
    required this.imageUrl,
    this.note = '',
  });

  final String id;

  /// `yyyy-MM-dd`.
  final String date;

  /// Either a `data:image/...;base64,...` URL (web) or an absolute file path
  /// (mobile/desktop). The backup exporter always normalises this to a data URL
  /// so backups stay portable and match the web app's format.
  final String imageUrl;

  /// What the user wrote about this shot. Empty when there is no note.
  final String note;

  ProgressPhoto copyWith({String? note, String? imageUrl}) {
    return ProgressPhoto(
      id: id,
      date: date,
      imageUrl: imageUrl ?? this.imageUrl,
      note: note ?? this.note,
    );
  }

  factory ProgressPhoto.fromJson(Map<String, dynamic> json) {
    return ProgressPhoto(
      id: jStr(json['id']),
      date: jStr(json['date']),
      imageUrl: jStr(json['imageUrl']),
      note: jStr(json['note']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'date': date,
        'imageUrl': imageUrl,
        'note': note,
      };
}
