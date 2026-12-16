import '../../core/utils/geo_polygon_utils.dart';
import 'region_data.dart';

/// Lifecycle status of a multiplayer game session.
enum GameStatus {
  lobby('lobby', 'Lobby'),
  active('active', 'Active'),
  paused('paused', 'Paused'),
  completed('completed', 'Completed'),
  abandoned('abandoned', 'Abandoned');

  const GameStatus(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static GameStatus fromWire(String? raw) {
    for (final s in GameStatus.values) {
      if (s.wireValue == raw) return s;
    }
    return GameStatus.lobby;
  }
}

/// Role inside a 1 Hider vs. 1–3 Seekers Transit-Only round.
enum PlayerRole {
  hider('hider', 'HIDER'),
  seeker('seeker', 'SEEKER');

  const PlayerRole(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static PlayerRole fromWire(String? raw) {
    return raw == 'hider' ? PlayerRole.hider : PlayerRole.seeker;
  }
}

/// Question answering policy modes configured per game.
enum AnsweringMode {
  manual('manual', 'Manual', 'Hider reads & answers every question manually'),
  autoSuggest(
    'auto_suggest',
    'Auto-Suggest + Confirm',
    'Backend computes the clue; Hider confirms before sending',
  ),
  autoSend(
    'auto_send',
    'Auto-Send (Reaction Window)',
    '45s grace countdown with Send Now / Hold 4:55 / Veto / Randomize',
  ),
  askEach(
    'ask_each',
    'Ask Each Question',
    'Prompt Hider on each question to answer manually or auto-compute',
  );

  const AnsweringMode(this.wireValue, this.label, this.description);

  final String wireValue;
  final String label;
  final String description;

  static AnsweringMode fromWire(String? raw) {
    for (final mode in AnsweringMode.values) {
      if (mode.wireValue == raw) return mode;
    }
    return AnsweringMode.autoSend;
  }
}

/// Per-game answering policy (Option A Auto-Send default; Photos always Manual).
class AnsweringPolicy {
  const AnsweringPolicy({
    this.defaultMode = AnsweringMode.autoSend,
    this.autoSendGraceSec = 45,
    this.categoryOverrides = const <String, AnsweringMode>{},
  });

  final AnsweringMode defaultMode;
  final int autoSendGraceSec;
  final Map<String, AnsweringMode> categoryOverrides;

  AnsweringMode modeForCategory(String categoryId) {
    final normalized = categoryId.trim().toLowerCase();
    if (normalized == 'photo' || normalized == 'photos') {
      return AnsweringMode.manual;
    }
    return categoryOverrides[normalized] ?? defaultMode;
  }

  AnsweringPolicy copyWith({
    AnsweringMode? defaultMode,
    int? autoSendGraceSec,
    Map<String, AnsweringMode>? categoryOverrides,
  }) {
    return AnsweringPolicy(
      defaultMode: defaultMode ?? this.defaultMode,
      autoSendGraceSec: autoSendGraceSec ?? this.autoSendGraceSec,
      categoryOverrides: categoryOverrides ?? this.categoryOverrides,
    );
  }

  Map<String, dynamic> toJson() {
    final overridesJson = <String, dynamic>{
      for (final entry in categoryOverrides.entries)
        if (entry.key != 'photo') entry.key: entry.value.wireValue,
      'photo': 'manual',
    };
    return <String, dynamic>{
      'defaultMode': defaultMode.wireValue,
      'autoSendGraceSec': autoSendGraceSec,
      'categoryOverrides': overridesJson,
    };
  }

  factory AnsweringPolicy.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AnsweringPolicy();
    final rawOverrides = json['categoryOverrides'];
    final parsedOverrides = <String, AnsweringMode>{};
    if (rawOverrides is Map) {
      for (final entry in rawOverrides.entries) {
        final key = entry.key.toString();
        if (key == 'photo' || key == 'photos') continue;
        parsedOverrides[key] = AnsweringMode.fromWire(entry.value?.toString());
      }
    }
    final grace = (json['autoSendGraceSec'] as num?)?.toInt() ?? 45;
    return AnsweringPolicy(
      defaultMode: AnsweringMode.fromWire(json['defaultMode']?.toString()),
      autoSendGraceSec: grace == 30 || grace == 60 ? grace : 45,
      categoryOverrides: parsedOverrides,
    );
  }
}

/// Signed-in participant inside a game lobby or live round.
class GamePlayer {
  const GamePlayer({
    required this.uid,
    required this.displayName,
    required this.role,
    required this.joinedAtEpochMs,
    this.photoUrl,
  });

  final String uid;
  final String displayName;
  final PlayerRole role;
  final int joinedAtEpochMs;
  final String? photoUrl;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'JL';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'role': role.wireValue,
      'joinedAtEpochMs': joinedAtEpochMs,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
    };
  }

  factory GamePlayer.fromJson(Map<String, dynamic> json) {
    return GamePlayer(
      uid: (json['uid'] ?? '').toString(),
      displayName: (json['displayName'] ?? 'Player').toString(),
      role: PlayerRole.fromWire(json['role']?.toString()),
      joinedAtEpochMs: (json['joinedAtEpochMs'] as num?)?.toInt() ?? 0,
      photoUrl: json['photoUrl']?.toString(),
    );
  }
}

/// Compact summary of the snapshotted Area Pack kept on `games/{gameId}`.
class AreaPackSummary {
  const AreaPackSummary({
    required this.sourcePackId,
    required this.name,
    required this.regionId,
    required this.stationCount,
    required this.areaSqKm,
    required this.municipalityCount,
    required this.poiCount,
    this.bounds,
  });

  final String sourcePackId;
  final String name;
  final String regionId;
  final int stationCount;
  final double areaSqKm;
  final int municipalityCount;
  final int poiCount;
  final GeoBounds? bounds;

  factory AreaPackSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const AreaPackSummary(
        sourcePackId: '',
        name: 'Lower Mainland',
        regionId: 'lower_mainland_bc',
        stationCount: 0,
        areaSqKm: 0,
        municipalityCount: 0,
        poiCount: 0,
      );
    }
    final rawBounds = json['bounds'];
    return AreaPackSummary(
      sourcePackId: (json['sourcePackId'] ?? '').toString(),
      name: (json['name'] ?? 'Lower Mainland').toString(),
      regionId: (json['regionId'] ?? 'lower_mainland_bc').toString(),
      stationCount: (json['stationCount'] as num?)?.toInt() ?? 0,
      areaSqKm: (json['areaSqKm'] as num?)?.toDouble() ?? 0.0,
      municipalityCount: (json['municipalityCount'] as num?)?.toInt() ?? 0,
      poiCount: (json['poiCount'] as num?)?.toInt() ?? 0,
      bounds: rawBounds is Map
          ? GeoBounds.fromJson(Map<String, dynamic>.from(rawBounds))
          : null,
    );
  }
}

/// Compact summary of the snapshotted Card Pack kept on `games/{gameId}`.
class CardPackSummary {
  const CardPackSummary({
    required this.sourcePackId,
    required this.name,
    required this.includesExpansion1,
    required this.totalCardCopies,
  });

  final String sourcePackId;
  final String name;
  final bool includesExpansion1;
  final int totalCardCopies;

  factory CardPackSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const CardPackSummary(
        sourcePackId: '',
        name: 'Base + Expansion 1',
        includesExpansion1: true,
        totalCardCopies: 0,
      );
    }
    return CardPackSummary(
      sourcePackId: (json['sourcePackId'] ?? '').toString(),
      name: (json['name'] ?? 'Base + Expansion 1').toString(),
      includesExpansion1: json['includesExpansion1'] != false,
      totalCardCopies: (json['totalCardCopies'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Cloud Storage paths for the immutable snapshots captured when the room was created.
class GameSnapshotPaths {
  const GameSnapshotPaths({
    required this.areaPackPath,
    required this.cardPackPath,
  });

  final String areaPackPath;
  final String cardPackPath;

  factory GameSnapshotPaths.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const GameSnapshotPaths(areaPackPath: '', cardPackPath: '');
    }
    return GameSnapshotPaths(
      areaPackPath: (json['areaPackPath'] ?? '').toString(),
      cardPackPath: (json['cardPackPath'] ?? '').toString(),
    );
  }
}

/// Completed round summary stored on `games/{gameId}.completedRounds`.
class CompletedRoundScore {
  const CompletedRoundScore({
    required this.roundNumber,
    required this.hiderUid,
    required this.hiderName,
    this.hiderPhotoUrl,
    required this.rawHidingSec,
    this.bonusSec = 0,
    required this.totalSec,
  });

  final int roundNumber;
  final String hiderUid;
  final String hiderName;
  final String? hiderPhotoUrl;
  final int rawHidingSec;
  final int bonusSec;
  final int totalSec;

  factory CompletedRoundScore.fromJson(Map<String, dynamic> json) {
    final rawSec = (json['rawHidingSec'] as num?)?.toInt() ?? 0;
    final bonusSec = (json['bonusSec'] as num?)?.toInt() ?? 0;
    final totalSec = (json['totalSec'] as num?)?.toInt() ?? (rawSec + bonusSec);
    return CompletedRoundScore(
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      hiderUid: (json['hiderUid'] ?? '').toString(),
      hiderName: (json['hiderName'] ?? 'Hider').toString(),
      hiderPhotoUrl: json['photoUrl']?.toString() ?? json['hiderPhotoUrl']?.toString(),
      rawHidingSec: rawSec,
      bonusSec: bonusSec,
      totalSec: totalSec,
    );
  }
}

/// Multiplayer game session stored under `games/{gameId}`.
class GameSession {
  const GameSession({
    required this.gameId,
    required this.roomCode,
    required this.hostUid,
    required this.status,
    required this.phase,
    required this.roundNumber,
    this.currentRoundId,
    required this.scale,
    required this.unitSystem,
    required this.etaDefaultEnabled,
    this.isDevMode = false,
    required this.answeringPolicy,
    required this.currentHiderUid,
    required this.playerUids,
    required this.rotationOrder,
    required this.players,
    this.completedRounds = const <CompletedRoundScore>[],
    required this.areaPackSummary,
    required this.cardPackSummary,
    required this.snapshotPaths,
    this.transportMode = 'transit_only',
    this.createdAtEpochMs = 0,
    this.updatedAtEpochMs = 0,
    this.roundStartedAtEpochMs,
  });

  final String gameId;
  final String roomCode;
  final String hostUid;
  final GameStatus status;
  final String phase;
  final int roundNumber;
  final String? currentRoundId;
  final String transportMode;
  final GameScale scale;
  final String unitSystem;
  final bool etaDefaultEnabled;
  final bool isDevMode;
  final AnsweringPolicy answeringPolicy;
  final String currentHiderUid;
  final List<String> playerUids;
  final List<String> rotationOrder;
  final List<GamePlayer> players;
  final List<CompletedRoundScore> completedRounds;
  final AreaPackSummary areaPackSummary;
  final CardPackSummary cardPackSummary;
  final GameSnapshotPaths snapshotPaths;
  final int createdAtEpochMs;
  final int updatedAtEpochMs;
  final int? roundStartedAtEpochMs;

  String get effectiveRoundId =>
      (currentRoundId != null && currentRoundId!.isNotEmpty)
          ? currentRoundId!
          : 'round_$roundNumber';

  bool isHost(String uid) => uid.isNotEmpty && uid == hostUid;

  PlayerRole? roleFor(String uid) {
    for (final p in players) {
      if (p.uid == uid) return p.role;
    }
    return null;
  }

  GamePlayer? get hider {
    for (final p in players) {
      if (p.role == PlayerRole.hider) return p;
    }
    return null;
  }

  List<GamePlayer> get seekers =>
      players.where((p) => p.role == PlayerRole.seeker).toList();

  bool get canStart {
    final hiderCount = players.where((p) => p.role == PlayerRole.hider).length;
    final seekerCount =
        players.where((p) => p.role == PlayerRole.seeker).length;
    final minPlayers = isDevMode ? 1 : 2;
    final minSeekers = isDevMode ? 0 : 1;
    return status == GameStatus.lobby &&
        players.length >= minPlayers &&
        players.length <= 4 &&
        hiderCount == 1 &&
        seekerCount >= minSeekers &&
        seekerCount <= 3;
  }

  /// Option 1B: Show lobby/active/paused games on Home while auto-hiding
  /// unstarted lobbies older than 24 hours so forgotten rooms never pile up.
  bool isVisibleOnHome({int? nowEpochMs}) {
    final activeStatus =
        status == GameStatus.lobby ||
        status == GameStatus.active ||
        status == GameStatus.paused;
    if (!activeStatus) return false;
    if (status == GameStatus.lobby && updatedAtEpochMs > 0) {
      final now = nowEpochMs ?? DateTime.now().millisecondsSinceEpoch;
      const maxLobbyAgeMs = 24 * 60 * 60 * 1000;
      if (now - updatedAtEpochMs >= maxLobbyAgeMs) {
        return false;
      }
    }
    return true;
  }

  factory GameSession.fromJson(String docId, Map<String, dynamic> json) {
    final rawPlayers = (json['players'] as List<dynamic>? ?? const []);
    final rawCompleted =
        (json['completedRounds'] as List<dynamic>? ?? const []);
    return GameSession(
      gameId: (json['gameId'] ?? docId).toString(),
      roomCode: (json['roomCode'] ?? '').toString(),
      hostUid: (json['hostUid'] ?? '').toString(),
      status: GameStatus.fromWire(json['status']?.toString()),
      phase: (json['phase'] ?? 'lobby').toString(),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      currentRoundId: json['currentRoundId']?.toString(),
      transportMode: (json['transportMode'] ?? 'transit_only').toString(),
      scale: GameScale.fromWire(json['scale']?.toString()),
      unitSystem: (json['unitSystem'] ?? 'metric').toString(),
      etaDefaultEnabled: json['etaDefaultEnabled'] == true,
      isDevMode: json['isDevMode'] == true,
      answeringPolicy: json['answeringPolicy'] is Map
          ? AnsweringPolicy.fromJson(
              Map<String, dynamic>.from(json['answeringPolicy'] as Map),
            )
          : const AnsweringPolicy(),
      currentHiderUid: (json['currentHiderUid'] ?? '').toString(),
      playerUids: (json['playerUids'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      rotationOrder: (json['rotationOrder'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      players: rawPlayers
          .whereType<Map>()
          .map((e) => GamePlayer.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      completedRounds: rawCompleted
          .whereType<Map>()
          .map((e) => CompletedRoundScore.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      areaPackSummary: json['areaPackSummary'] is Map
          ? AreaPackSummary.fromJson(
              Map<String, dynamic>.from(json['areaPackSummary'] as Map),
            )
          : AreaPackSummary.fromJson(null),
      cardPackSummary: json['cardPackSummary'] is Map
          ? CardPackSummary.fromJson(
              Map<String, dynamic>.from(json['cardPackSummary'] as Map),
            )
          : CardPackSummary.fromJson(null),
      snapshotPaths: json['snapshotPaths'] is Map
          ? GameSnapshotPaths.fromJson(
              Map<String, dynamic>.from(json['snapshotPaths'] as Map),
            )
          : GameSnapshotPaths.fromJson(null),
      createdAtEpochMs: (json['createdAtEpochMs'] as num?)?.toInt() ?? 0,
      updatedAtEpochMs: (json['updatedAtEpochMs'] as num?)?.toInt() ?? 0,
      roundStartedAtEpochMs:
          (json['roundStartedAtEpochMs'] as num?)?.toInt(),
    );
  }
}
