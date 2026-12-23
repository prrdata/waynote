enum JournalMood {
  calm('Calm', 'Leaf'),
  inspired('Inspired', 'Spark'),
  curious('Curious', 'Compass'),
  grateful('Grateful', 'Sun'),
  rested('Rested', 'Cloud');

  const JournalMood(this.label, this.tag);
  final String label;
  final String tag;

  static JournalMood fromName(String? raw) =>
      JournalMood.values.firstWhere((m) => m.name == raw, orElse: () => JournalMood.calm);
}

/// Private, on-device reflection tied to an area or place the user visited.
/// Never uploaded to any server; wiped completely by "Delete all local data".
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.areaId,
    required this.areaName,
    required this.mood,
    required this.note,
    required this.lightTag,
    required this.createdAt,
    this.placeId,
    this.placeName,
  });

  final String id;
  final String areaId;
  final String areaName;
  final String? placeId;
  final String? placeName;
  final JournalMood mood;
  final String note;
  final String lightTag; // e.g., 'Golden hour', 'Quiet morning'
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'areaId': areaId,
        'areaName': areaName,
        'placeId': placeId,
        'placeName': placeName,
        'mood': mood.name,
        'note': note,
        'lightTag': lightTag,
        'createdAt': createdAt.toIso8601String(),
      };

  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
        id: j['id'] as String,
        areaId: j['areaId'] as String,
        areaName: j['areaName'] as String,
        placeId: j['placeId'] as String?,
        placeName: j['placeName'] as String?,
        mood: JournalMood.fromName(j['mood'] as String?),
        note: (j['note'] as String?) ?? '',
        lightTag: (j['lightTag'] as String?) ?? 'Quiet moment',
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now().toUtc(),
      );
}
