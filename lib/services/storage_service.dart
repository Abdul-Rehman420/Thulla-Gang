import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game_engine/game_engine.dart';

class PlayerProfile {
  const PlayerProfile({
    this.nickname = 'Player',
    this.avatarId = 'avatar_01',
  });

  final String nickname;
  final String avatarId;

  PlayerProfile copyWith({String? nickname, String? avatarId}) =>
      PlayerProfile(
        nickname: nickname ?? this.nickname,
        avatarId: avatarId ?? this.avatarId,
      );

  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'avatarId': avatarId,
      };

  factory PlayerProfile.fromJson(Map<String, dynamic> json) => PlayerProfile(
        nickname: (json['nickname'] as String?) ?? 'Player',
        avatarId: (json['avatarId'] as String?) ?? 'avatar_01',
      );
}

class AppSettings {
  const AppSettings({
    this.masterVolume = 1.0,
    this.musicVolume = 0.45,
    this.sfxVolume = 0.85,
    this.muted = false,
    this.vibrationEnabled = true,
    this.reducedMotion = false,
    this.voiceCalloutsEnabled = true,
    this.defaultSortMode = HandSortMode.bySuit,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
  });

  final double masterVolume;
  final double musicVolume;
  final double sfxVolume;
  final bool muted;
  final bool vibrationEnabled;
  final bool reducedMotion;
  final bool voiceCalloutsEnabled;
  final HandSortMode defaultSortMode;
  final String supabaseUrl;
  final String supabaseAnonKey;

  double get effectiveMusicVolume => muted ? 0.0 : masterVolume * musicVolume;
  double get effectiveSfxVolume => muted ? 0.0 : masterVolume * sfxVolume;

  AppSettings copyWith({
    double? masterVolume,
    double? musicVolume,
    double? sfxVolume,
    bool? muted,
    bool? vibrationEnabled,
    bool? reducedMotion,
    bool? voiceCalloutsEnabled,
    HandSortMode? defaultSortMode,
    String? supabaseUrl,
    String? supabaseAnonKey,
  }) =>
      AppSettings(
        masterVolume: masterVolume ?? this.masterVolume,
        musicVolume: musicVolume ?? this.musicVolume,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        muted: muted ?? this.muted,
        vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
        reducedMotion: reducedMotion ?? this.reducedMotion,
        voiceCalloutsEnabled: voiceCalloutsEnabled ?? this.voiceCalloutsEnabled,
        defaultSortMode: defaultSortMode ?? this.defaultSortMode,
        supabaseUrl: supabaseUrl ?? this.supabaseUrl,
        supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      );

  Map<String, dynamic> toJson() => {
        'masterVolume': masterVolume,
        'musicVolume': musicVolume,
        'sfxVolume': sfxVolume,
        'muted': muted,
        'vibrationEnabled': vibrationEnabled,
        'reducedMotion': reducedMotion,
        'voiceCalloutsEnabled': voiceCalloutsEnabled,
        'defaultSortMode': defaultSortMode.name,
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        masterVolume: ((json['masterVolume'] as num?) ?? 1.0).toDouble(),
        musicVolume: ((json['musicVolume'] as num?) ?? 0.45).toDouble(),
        sfxVolume: ((json['sfxVolume'] as num?) ?? 0.85).toDouble(),
        muted: (json['muted'] as bool?) ?? false,
        vibrationEnabled: (json['vibrationEnabled'] as bool?) ?? true,
        reducedMotion: (json['reducedMotion'] as bool?) ?? false,
        voiceCalloutsEnabled: (json['voiceCalloutsEnabled'] as bool?) ?? true,
        defaultSortMode: HandSortMode.fromName(
          (json['defaultSortMode'] as String?) ?? 'bySuit',
        ),
        supabaseUrl: (json['supabaseUrl'] as String?) ?? '',
        supabaseAnonKey: (json['supabaseAnonKey'] as String?) ?? '',
      );
}

class MatchHistoryEntry {
  const MatchHistoryEntry({
    required this.matchId,
    required this.roomCode,
    required this.completedAtEpochMs,
    required this.durationSeconds,
    required this.playerNames,
    required this.winnerName,
    required this.bhabhiName,
    required this.totalTricks,
    required this.totalThullas,
  });

  final String matchId;
  final String roomCode;
  final int completedAtEpochMs;
  final int durationSeconds;
  final List<String> playerNames;
  final String winnerName;
  final String bhabhiName;
  final int totalTricks;
  final int totalThullas;

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'roomCode': roomCode,
        'completedAtEpochMs': completedAtEpochMs,
        'durationSeconds': durationSeconds,
        'playerNames': playerNames,
        'winnerName': winnerName,
        'bhabhiName': bhabhiName,
        'totalTricks': totalTricks,
        'totalThullas': totalThullas,
      };

  factory MatchHistoryEntry.fromJson(Map<String, dynamic> json) =>
      MatchHistoryEntry(
        matchId: json['matchId'] as String,
        roomCode: json['roomCode'] as String,
        completedAtEpochMs: json['completedAtEpochMs'] as int,
        durationSeconds: (json['durationSeconds'] as int?) ?? 0,
        playerNames: (json['playerNames'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        winnerName: (json['winnerName'] as String?) ?? '-',
        bhabhiName: (json['bhabhiName'] as String?) ?? '-',
        totalTricks: (json['totalTricks'] as int?) ?? 0,
        totalThullas: (json['totalThullas'] as int?) ?? 0,
      );
}

class LocalPlayerStats {
  const LocalPlayerStats({
    required this.nickname,
    this.matchesPlayed = 0,
    this.matchesWon = 0,
    this.bhabhiCount = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.thullasGiven = 0,
    this.thullasReceived = 0,
  });

  final String nickname;
  final int matchesPlayed;
  final int matchesWon;
  final int bhabhiCount;
  final int currentStreak;
  final int longestStreak;
  final int thullasGiven;
  final int thullasReceived;

  double get winRate =>
      matchesPlayed == 0 ? 0.0 : (matchesWon / matchesPlayed) * 100.0;

  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'matchesPlayed': matchesPlayed,
        'matchesWon': matchesWon,
        'bhabhiCount': bhabhiCount,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'thullasGiven': thullasGiven,
        'thullasReceived': thullasReceived,
      };

  factory LocalPlayerStats.fromJson(Map<String, dynamic> json) =>
      LocalPlayerStats(
        nickname: json['nickname'] as String,
        matchesPlayed: (json['matchesPlayed'] as int?) ?? 0,
        matchesWon: (json['matchesWon'] as int?) ?? 0,
        bhabhiCount: (json['bhabhiCount'] as int?) ?? 0,
        currentStreak: (json['currentStreak'] as int?) ?? 0,
        longestStreak: (json['longestStreak'] as int?) ?? 0,
        thullasGiven: (json['thullasGiven'] as int?) ?? 0,
        thullasReceived: (json['thullasReceived'] as int?) ?? 0,
      );
}

class SavedSessionInfo {
  const SavedSessionInfo({
    required this.wsUrl,
    required this.roomCode,
    required this.sessionToken,
  });

  final String wsUrl;
  final String roomCode;
  final String sessionToken;

  Map<String, dynamic> toJson() => {
        'wsUrl': wsUrl,
        'roomCode': roomCode,
        'sessionToken': sessionToken,
      };

  factory SavedSessionInfo.fromJson(Map<String, dynamic> json) =>
      SavedSessionInfo(
        wsUrl: json['wsUrl'] as String,
        roomCode: json['roomCode'] as String,
        sessionToken: json['sessionToken'] as String,
      );
}

class StorageService extends ChangeNotifier {
  static const _kProfile = 'tm_profile_v1';
  static const _kSettings = 'tm_settings_v1';
  static const _kHistory = 'tm_history_v1';
  static const _kStats = 'tm_stats_v1';
  static const _kSession = 'tm_last_session_v1';
  static const _kHostSnap = 'tm_host_snapshot_v1';

  SharedPreferences? _prefs;
  PlayerProfile _profile = const PlayerProfile();
  AppSettings _settings = const AppSettings();
  List<MatchHistoryEntry> _history = const [];
  Map<String, LocalPlayerStats> _stats = const {};
  SavedSessionInfo? _savedSession;
  Map<String, dynamic>? _hostSnapshot;

  PlayerProfile get profile => _profile;
  AppSettings get settings => _settings;
  List<MatchHistoryEntry> get history => _history;
  List<LocalPlayerStats> get leaderboard {
    final list = _stats.values.toList();
    list.sort((a, b) {
      final w = b.matchesWon.compareTo(a.matchesWon);
      if (w != 0) return w;
      return a.bhabhiCount.compareTo(b.bhabhiCount);
    });
    return list;
  }

  SavedSessionInfo? get savedSession => _savedSession;
  Map<String, dynamic>? get hostSnapshot => _hostSnapshot;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final pStr = _prefs!.getString(_kProfile);
      if (pStr != null) {
        _profile =
            PlayerProfile.fromJson(jsonDecode(pStr) as Map<String, dynamic>);
      }
      final sStr = _prefs!.getString(_kSettings);
      if (sStr != null) {
        _settings =
            AppSettings.fromJson(jsonDecode(sStr) as Map<String, dynamic>);
      }
      final hStr = _prefs!.getString(_kHistory);
      if (hStr != null) {
        _history = (jsonDecode(hStr) as List<dynamic>)
            .map((e) => MatchHistoryEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      final stStr = _prefs!.getString(_kStats);
      if (stStr != null) {
        final raw = jsonDecode(stStr) as Map<String, dynamic>;
        _stats = raw.map(
          (k, v) => MapEntry(
            k,
            LocalPlayerStats.fromJson(v as Map<String, dynamic>),
          ),
        );
      }
      final sessStr = _prefs!.getString(_kSession);
      if (sessStr != null) {
        _savedSession = SavedSessionInfo.fromJson(
          jsonDecode(sessStr) as Map<String, dynamic>,
        );
      }
      final snapStr = _prefs!.getString(_kHostSnap);
      if (snapStr != null) {
        _hostSnapshot = jsonDecode(snapStr) as Map<String, dynamic>;
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> saveProfile(PlayerProfile profile) async {
    _profile = profile;
    await _prefs?.setString(_kProfile, jsonEncode(profile.toJson()));
    notifyListeners();
  }

  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
    await _prefs?.setString(_kSettings, jsonEncode(settings.toJson()));
    notifyListeners();
  }

  Future<void> saveSession(SavedSessionInfo? session) async {
    _savedSession = session;
    if (session == null) {
      await _prefs?.remove(_kSession);
    } else {
      await _prefs?.setString(_kSession, jsonEncode(session.toJson()));
    }
    notifyListeners();
  }

  Future<void> saveHostSnapshot(Map<String, dynamic>? snap) async {
    _hostSnapshot = snap;
    if (snap == null) {
      await _prefs?.remove(_kHostSnap);
    } else {
      await _prefs?.setString(_kHostSnap, jsonEncode(snap));
    }
    notifyListeners();
  }

  Future<void> recordCompletedMatch(PlayerMatchView view) async {
    if (view.phase != GamePhase.matchCompleted) return;
    if (_history.any((h) => h.matchId == view.matchId)) return;

    final winner = view.players
        .where((p) => p.id == view.winnerPlayerId)
        .firstOrNull;
    final bhabhi = view.players
        .where((p) => p.id == view.bhabhiPlayerId)
        .firstOrNull;
    final endMs =
        view.completedAtEpochMs ?? DateTime.now().millisecondsSinceEpoch;
    final durSec = ((endMs - view.startedAtEpochMs) / 1000).round().clamp(0, 86400);

    final entry = MatchHistoryEntry(
      matchId: view.matchId,
      roomCode: view.roomCode,
      completedAtEpochMs: endMs,
      durationSeconds: durSec,
      playerNames: view.players.map((p) => p.name).toList(),
      winnerName: winner?.name ?? '-',
      bhabhiName: bhabhi?.name ?? '-',
      totalTricks: view.trickNumber,
      totalThullas: view.totalThullas,
    );

    final nextHistory = [entry, ..._history];
    if (nextHistory.length > 50) nextHistory.removeLast();
    _history = nextHistory;

    final nextStats = Map<String, LocalPlayerStats>.from(_stats);
    for (final p in view.players) {
      final key = p.name.trim().toLowerCase();
      final prev = nextStats[key] ?? LocalPlayerStats(nickname: p.name);
      final isWin = p.id == view.winnerPlayerId;
      final isBhabhi = p.id == view.bhabhiPlayerId;
      final newStreak = isWin ? prev.currentStreak + 1 : 0;
      final bestStreak =
          newStreak > prev.longestStreak ? newStreak : prev.longestStreak;
      nextStats[key] = LocalPlayerStats(
        nickname: p.name,
        matchesPlayed: prev.matchesPlayed + 1,
        matchesWon: prev.matchesWon + (isWin ? 1 : 0),
        bhabhiCount: prev.bhabhiCount + (isBhabhi ? 1 : 0),
        currentStreak: newStreak,
        longestStreak: bestStreak,
        thullasGiven: prev.thullasGiven + p.stats.thullasGiven,
        thullasReceived: prev.thullasReceived + p.stats.thullasReceived,
      );
    }
    _stats = nextStats;

    await _prefs?.setString(
      _kHistory,
      jsonEncode(_history.map((e) => e.toJson()).toList()),
    );
    await _prefs?.setString(
      _kStats,
      jsonEncode(_stats.map((k, v) => MapEntry(k, v.toJson()))),
    );
    notifyListeners();
  }
}
