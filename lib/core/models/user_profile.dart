/// Aggregate career statistics stored under `users/{uid}.careerStats`.
class CareerStats {
  const CareerStats({
    this.gamesPlayed = 0,
    this.roundsHidden = 0,
    this.bestHidingTimeSec = 0,
    this.totalQuestionsAnswered = 0,
    this.totalCursesCast = 0,
    this.totalDistanceKm = 0.0,
  });

  final int gamesPlayed;
  final int roundsHidden;
  final int bestHidingTimeSec;
  final int totalQuestionsAnswered;
  final int totalCursesCast;
  final double totalDistanceKm;

  factory CareerStats.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const CareerStats();
    return CareerStats(
      gamesPlayed: (map['gamesPlayed'] as num?)?.toInt() ?? 0,
      roundsHidden: (map['roundsHidden'] as num?)?.toInt() ?? 0,
      bestHidingTimeSec: (map['bestHidingTimeSec'] as num?)?.toInt() ?? 0,
      totalQuestionsAnswered:
          (map['totalQuestionsAnswered'] as num?)?.toInt() ?? 0,
      totalCursesCast: (map['totalCursesCast'] as num?)?.toInt() ?? 0,
      totalDistanceKm: (map['totalDistanceKm'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'gamesPlayed': gamesPlayed,
      'roundsHidden': roundsHidden,
      'bestHidingTimeSec': bestHidingTimeSec,
      'totalQuestionsAnswered': totalQuestionsAnswered,
      'totalCursesCast': totalCursesCast,
      'totalDistanceKm': totalDistanceKm,
    };
  }

  /// Formats [bestHidingTimeSec] as `HH:MM:SS` for broadcast clock cards.
  String get formattedBestHidingTime {
    final safeSeconds = bestHidingTimeSec < 0 ? 0 : bestHidingTimeSec;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;
    final hh = hours.toString().padLeft(2, '0');
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CareerStats &&
          runtimeType == other.runtimeType &&
          gamesPlayed == other.gamesPlayed &&
          roundsHidden == other.roundsHidden &&
          bestHidingTimeSec == other.bestHidingTimeSec &&
          totalQuestionsAnswered == other.totalQuestionsAnswered &&
          totalCursesCast == other.totalCursesCast &&
          totalDistanceKm == other.totalDistanceKm;

  @override
  int get hashCode => Object.hash(
    gamesPlayed,
    roundsHidden,
    bestHidingTimeSec,
    totalQuestionsAnswered,
    totalCursesCast,
    totalDistanceKm,
  );
}

/// Authenticated player profile persisted at `users/{uid}` in Cloud Firestore.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    this.email,
    this.photoUrl,
    this.providerIds = const <String>[],
    this.createdAt,
    this.lastSignedInAt,
    this.careerStats = const CareerStats(),
  });

  final String uid;
  final String displayName;
  final String? email;
  final String? photoUrl;
  final List<String> providerIds;
  final DateTime? createdAt;
  final DateTime? lastSignedInAt;
  final CareerStats careerStats;

  /// One- or two-letter uppercase monogram for avatar fallbacks.
  String get initials {
    final source = displayName.trim().isNotEmpty
        ? displayName.trim()
        : (email?.split('@').first ?? '').trim();
    if (source.isEmpty) return 'JL';
    final parts = source
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    final single = parts.first;
    if (single.length >= 2) {
      return single.substring(0, 2).toUpperCase();
    }
    return single[0].toUpperCase();
  }

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    final rawName = (map['displayName'] as String?)?.trim();
    final email = (map['email'] as String?)?.trim();
    final fallbackName = (email != null && email.isNotEmpty)
        ? email.split('@').first
        : 'Player';
    final rawProviders = map['providerIds'];
    final providerIds = rawProviders is Iterable
        ? rawProviders.map((e) => e.toString()).toList()
        : const <String>[];

    return UserProfile(
      uid: uid,
      displayName: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : fallbackName,
      email: (email != null && email.isNotEmpty) ? email : null,
      photoUrl: (map['photoUrl'] as String?)?.trim(),
      providerIds: providerIds,
      createdAt: _parseDateTime(map['createdAt']),
      lastSignedInAt: _parseDateTime(map['lastSignedInAt']),
      careerStats: CareerStats.fromMap(
        map['careerStats'] is Map
            ? Map<String, dynamic>.from(map['careerStats'] as Map)
            : null,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'providerIds': providerIds,
      'createdAt': createdAt?.toUtc().toIso8601String(),
      'lastSignedInAt': lastSignedInAt?.toUtc().toIso8601String(),
      'careerStats': careerStats.toMap(),
    };
  }

  UserProfile copyWith({
    String? uid,
    String? displayName,
    String? email,
    String? photoUrl,
    List<String>? providerIds,
    DateTime? createdAt,
    DateTime? lastSignedInAt,
    CareerStats? careerStats,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      providerIds: providerIds ?? this.providerIds,
      createdAt: createdAt ?? this.createdAt,
      lastSignedInAt: lastSignedInAt ?? this.lastSignedInAt,
      careerStats: careerStats ?? this.careerStats,
    );
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }
    try {
      // Supports Firestore Timestamp.toDate() without importing cloud_firestore.
      final dynamic ts = value;
      final dynamic dt = ts.toDate();
      if (dt is DateTime) return dt;
    } catch (_) {
      // Ignore unrecognized timestamp objects.
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfile &&
          runtimeType == other.runtimeType &&
          uid == other.uid &&
          displayName == other.displayName &&
          email == other.email &&
          photoUrl == other.photoUrl &&
          careerStats == other.careerStats;

  @override
  int get hashCode =>
      Object.hash(uid, displayName, email, photoUrl, careerStats);
}
