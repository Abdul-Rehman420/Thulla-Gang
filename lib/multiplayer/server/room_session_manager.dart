import 'dart:async';
import 'dart:math';

import '../../game_engine/game_engine.dart';
import '../protocol/messages.dart';

typedef SendToConnection = void Function(String connectionId, WireMessage msg);
typedef SnapshotCallback = void Function(Map<String, dynamic> snapshot);

class _PlayerSession {
  _PlayerSession({
    required this.playerId,
    required this.sessionToken,
    required this.info,
    this.connectionId,
  });

  final String playerId;
  final String sessionToken;
  LobbyPlayerInfo info;
  String? connectionId;
}

/// Authoritative host-side room, session, and match coordinator.
/// Pure Dart — usable both inside the real WebSocket server and in unit/multiplayer tests.
class RoomSessionManager {
  RoomSessionManager({
    required this.roomCode,
    required this.joinUrl,
    required this.sendToConnection,
    this.onSnapshotChanged,
    RuleConfig? initialConfig,
    Random? random,
    this.normalTrickDisplayDuration = const Duration(milliseconds: 1000),
    this.thullaDisplayDuration = const Duration(milliseconds: 2900),
    this.trickCollectDuration = const Duration(milliseconds: 450),
    this.botThinkDuration = const Duration(milliseconds: 800),
    this.botManualPickDuration = const Duration(milliseconds: 1600),
    this.useDeferredResolution = true,
  })  : _config = initialConfig ?? const RuleConfig(),
        _rng = random ?? Random.secure();

  final String roomCode;
  String joinUrl;
  final SendToConnection sendToConnection;
  final SnapshotCallback? onSnapshotChanged;
  final Random _rng;
  final ThullaEngine _engine = const ThullaEngine();
  final BotDecisionEngine _botAi = const BotDecisionEngine();
  final BotTableMemory _botMemory = BotTableMemory();
  final Duration normalTrickDisplayDuration;
  final Duration thullaDisplayDuration;
  final Duration trickCollectDuration;
  final Duration botThinkDuration;
  final Duration botManualPickDuration;
  final bool useDeferredResolution;

  final List<_PlayerSession> _sessions = [];
  final Map<String, String> _connToPlayerId = {};
  final Map<String, SessionPlayerScore> _sessionScores = {};
  String? _lastScoredMatchId;

  RuleConfig _config;
  bool _isLocked = false;
  int _matchNumber = 0;
  int _dealerIndex = 0;
  int _botSeq = 0;
  MatchState? _matchState;
  Timer? _turnTimer;
  Timer? _resolutionTimer;
  Timer? _botTimer;

  RuleConfig get config => _config;
  bool get isLocked => _isLocked;
  MatchState? get matchState => _matchState;
  bool get isMatchInProgress =>
      _matchState != null && _matchState!.phase != GamePhase.matchCompleted;
  int get playerCount => _sessions.length;
  String get hostName => _sessions.isNotEmpty ? _sessions.first.info.name : 'Host';

  static String generateRoomCode([Random? rng]) {
    final r = rng ?? Random.secure();
    final digits = 1000 + r.nextInt(9000);
    return 'TH$digits';
  }

  String _generateToken() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(24, (_) => chars[_rng.nextInt(chars.length)]).join();
  }

  GamePhase get currentRoomPhase {
    if (_matchState != null) return _matchState!.phase;
    if (_sessions.length >= 2 && _sessions.every((s) => s.info.isReady)) {
      return GamePhase.lobbyReady;
    }
    return GamePhase.lobbyWaiting;
  }

  RoomStateSnapshot buildRoomSnapshot() {
    final scores = _sessionScores.values.toList()
      ..sort((a, b) {
        final cmpWins = b.wins.compareTo(a.wins);
        if (cmpWins != 0) return cmpWins;
        final cmpBhabhi = a.bhabhis.compareTo(b.bhabhis);
        if (cmpBhabhi != 0) return cmpBhabhi;
        return b.thullasGiven.compareTo(a.thullasGiven);
      });
    return RoomStateSnapshot(
      roomCode: roomCode,
      joinUrl: joinUrl,
      phase: currentRoomPhase,
      config: _config,
      players: _sessions.map((s) => s.info).toList(),
      isLocked: _isLocked,
      matchNumber: _matchNumber,
      sessionScores: scores,
    );
  }

  /// Handle an incoming WebSocket message from [connectionId].
  void handleMessage(String connectionId, WireMessage msg) {
    switch (msg.type) {
      case MsgType.ping:
        sendToConnection(connectionId, const WireMessage(MsgType.pong));
        return;
      case MsgType.joinRoom:
        _handleJoin(connectionId, msg.payload);
        return;
      default:
        break;
    }

    final playerId = _connToPlayerId[connectionId];
    if (playerId == null) {
      sendToConnection(
        connectionId,
        const WireMessage(MsgType.actionRejected, {
          'errorCode': 'UNAUTHORIZED',
          'message': 'You must join the room first.',
        }),
      );
      return;
    }

    switch (msg.type) {
      case MsgType.setReady:
        _handleSetReady(playerId, (msg.payload['ready'] as bool?) ?? false);
      case MsgType.updateConfig:
        _handleUpdateConfig(playerId, msg.payload);
      case MsgType.toggleLock:
        _handleToggleLock(playerId, (msg.payload['locked'] as bool?) ?? false);
      case MsgType.kickPlayer:
        _handleKick(playerId, msg.payload['targetPlayerId'] as String?);
      case MsgType.addBot:
        _handleAddBot(
          playerId,
          BotDifficulty.fromName(
            (msg.payload['difficulty'] as String?) ?? 'medium',
          ),
        );
      case MsgType.removeBot:
        _handleKick(playerId, msg.payload['botPlayerId'] as String?);
      case MsgType.reorderSeat:
        _handleReorderSeat(
          playerId,
          msg.payload['playerId'] as String?,
          msg.payload['newIndex'] as int?,
        );
      case MsgType.startMatch:
        _handleStartMatch(playerId, isRematch: false);
      case MsgType.startRematch:
        _handleStartMatch(playerId, isRematch: true);
      case MsgType.playCard:
        _handlePlayCard(
          connectionId,
          playerId,
          msg.payload['cardId'] as String? ?? '',
          msg.payload['actionId'] as String?,
        );
      case MsgType.selectManualCard:
        _handleSelectManualCard(
          connectionId,
          playerId,
          msg.payload['selectionId'] as String?,
          (msg.payload['slotIndex'] as int?) ?? -1,
          msg.payload['actionId'] as String?,
        );
      case MsgType.requestCard:
        _handleRequestCard(
          connectionId,
          playerId,
          msg.payload['targetPlayerId'] as String? ?? '',
        );
      case MsgType.respondCardRequest:
        _handleRespondCardRequest(
          connectionId,
          playerId,
          msg.payload['requestId'] as String? ?? '',
          (msg.payload['accept'] as bool?) ?? false,
        );
      case MsgType.sendEmote:
        _handleEmote(playerId, msg.payload);
      case MsgType.requestResync:
        _sendFullStateToPlayer(playerId);
      case MsgType.pauseToggle:
        _handlePauseToggle(playerId);
      case MsgType.leaveRoom:
        _handleLeave(connectionId, playerId);
      default:
        break;
    }
  }

  /// Called when a WebSocket connection drops unexpectedly.
  void handleDisconnect(String connectionId) {
    final playerId = _connToPlayerId.remove(connectionId);
    if (playerId == null) return;

    final session = _findSession(playerId);
    if (session == null || session.connectionId != connectionId) return;

    session.connectionId = null;
    session.info = session.info.copyWith(connected: false);

    if (_matchState != null) {
      final updatedPlayers = _matchState!.players
          .map((p) => p.id == playerId ? p.copyWith(connected: false) : p)
          .toList();
      _matchState = _matchState!.copyWith(
        players: List<MatchPlayer>.unmodifiable(updatedPlayers),
        stateVersion: _matchState!.stateVersion + 1,
      );

      if (_matchState!.phase.isPlayablePhase || _matchState!.isResolvingTrick) {
        switch (_config.disconnectPolicy) {
          case DisconnectPolicy.pauseAndWait:
            _cancelTurnTimer();
            _cancelResolutionTimer();
            _cancelBotTimer();
            _matchState = _engine.pauseMatch(
              _matchState!,
              '${session.info.name} disconnected. Waiting to reconnect...',
            );
          case DisconnectPolicy.autoPlay:
            if (_matchState!.phase.isPlayablePhase &&
                _matchState!.currentTurnPlayerId == playerId) {
              _triggerAutoPlay(playerId);
            }
          case DisconnectPolicy.abandonMatch:
            _cancelTurnTimer();
            _cancelResolutionTimer();
            _cancelBotTimer();
            _matchState = null;
        }
      }
      _persistSnapshot();
      _broadcastMatchState();
    }

    _broadcastRoomState();
  }

  void _handleJoin(String connectionId, Map<String, dynamic> payload) {
    final requestedRoom =
        (payload['roomCode'] as String? ?? '').trim().toUpperCase();
    if (requestedRoom != roomCode.toUpperCase()) {
      sendToConnection(
        connectionId,
        const WireMessage(MsgType.joinRejected, {
          'errorCode': 'INVALID_ROOM_CODE',
          'message': 'Room code does not match this host.',
        }),
      );
      return;
    }

    final providedToken = payload['sessionToken'] as String?;
    final nickname = (payload['nickname'] as String? ?? 'Player').trim();
    final safeName = nickname.isEmpty
        ? 'Player ${_sessions.length + 1}'
        : (nickname.length > 18 ? nickname.substring(0, 18) : nickname);
    final avatarId = (payload['avatarId'] as String?) ?? 'avatar_01';
    final clientType = (payload['clientType'] as String?) ?? 'native';

    // 1. Reconnection by persistent sessionToken
    if (providedToken != null && providedToken.isNotEmpty) {
      final existing = _sessions
          .where((s) => s.sessionToken == providedToken)
          .firstOrNull;
      if (existing != null) {
        if (existing.connectionId != null &&
            existing.connectionId != connectionId) {
          _connToPlayerId.remove(existing.connectionId);
        }
        existing.connectionId = connectionId;
        existing.info = existing.info.copyWith(
          connected: true,
          clientType: clientType,
        );
        _connToPlayerId[connectionId] = existing.playerId;

        if (_matchState != null) {
          final updatedPlayers = _matchState!.players
              .map((p) => p.id == existing.playerId
                  ? p.copyWith(connected: true)
                  : p)
              .toList();
          _matchState = _matchState!.copyWith(
            players: List<MatchPlayer>.unmodifiable(updatedPlayers),
            stateVersion: _matchState!.stateVersion + 1,
          );
          // Auto-resume if all match players are connected again
          if (_matchState!.phase == GamePhase.matchPaused &&
              _matchState!.players.every((p) => p.connected)) {
            _matchState = _engine.resumeMatch(_matchState!);
            if (_matchState!.isResolvingTrick) {
              _armResolutionTimerIfNeeded();
            } else {
              if (_matchState!.isManualCardSelection) {
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _armBotTurnIfNeeded();
      return;
    }

    _armTurnTimer();
              _armBotTurnIfNeeded();
            }
          }
          _persistSnapshot();
        }

        sendToConnection(
          connectionId,
          WireMessage(MsgType.joinAccepted, {
            'playerId': existing.playerId,
            'sessionToken': existing.sessionToken,
            'roomState': buildRoomSnapshot().toJson(),
            if (_matchState != null)
              'matchView': _engine
                  .projectForPlayer(_matchState!, existing.playerId)
                  .toJson(),
          }),
        );
        _broadcastRoomState();
        if (_matchState != null) _broadcastMatchState();
        return;
      }
    }

    // 2. Reject new joins if match already in progress, room locked, or room full
    if (isMatchInProgress) {
      sendToConnection(
        connectionId,
        const WireMessage(MsgType.joinRejected, {
          'errorCode': 'MATCH_IN_PROGRESS',
          'message': 'Match already in progress. Only existing players may reconnect.',
        }),
      );
      return;
    }
    if (_isLocked) {
      sendToConnection(
        connectionId,
        const WireMessage(MsgType.joinRejected, {
          'errorCode': 'ROOM_LOCKED',
          'message': 'This room is locked by the host.',
        }),
      );
      return;
    }
    if (_sessions.length >= _config.maxPlayers) {
      sendToConnection(
        connectionId,
        const WireMessage(MsgType.joinRejected, {
          'errorCode': 'ROOM_FULL',
          'message': 'Room is full.',
        }),
      );
      return;
    }

    // 3. Create new player session
    final isHost = _sessions.isEmpty;
    final playerId = 'p_${_sessions.length + 1}_${_rng.nextInt(9999)}';
    final token = _generateToken();
    final info = LobbyPlayerInfo(
      id: playerId,
      seatIndex: _sessions.length,
      name: safeName,
      avatarId: avatarId,
      isHost: isHost,
      isReady: isHost, // Host is ready by default
      connected: true,
      clientType: clientType,
    );
    final session = _PlayerSession(
      playerId: playerId,
      sessionToken: token,
      info: info,
      connectionId: connectionId,
    );
    _sessions.add(session);
    _connToPlayerId[connectionId] = playerId;

    sendToConnection(
      connectionId,
      WireMessage(MsgType.joinAccepted, {
        'playerId': playerId,
        'sessionToken': token,
        'roomState': buildRoomSnapshot().toJson(),
      }),
    );
    _broadcastRoomState();
  }

  void _handleSetReady(String playerId, bool ready) {
    if (isMatchInProgress) return;
    final session = _findSession(playerId);
    if (session == null) return;
    session.info = session.info.copyWith(isReady: ready);
    _broadcastRoomState();
  }

  void _handleUpdateConfig(String playerId, Map<String, dynamic> payload) {
    if (isMatchInProgress) return;
    if (!_isHost(playerId)) return;
    final next = RuleConfig.fromJson(payload);
    final clampedMax =
        next.maxPlayers < _sessions.length ? _sessions.length : next.maxPlayers;
    _config = next.copyWith(maxPlayers: clampedMax.clamp(2, 7));
    _broadcastRoomState();
  }

  void _handleToggleLock(String playerId, bool locked) {
    if (!_isHost(playerId)) return;
    _isLocked = locked;
    _broadcastRoomState();
  }

  void _handleKick(String playerId, String? targetId) {
    if (isMatchInProgress || !_isHost(playerId) || targetId == null) return;
    if (targetId == playerId) return;
    final idx = _sessions.indexWhere((s) => s.playerId == targetId);
    if (idx < 0) return;
    final removed = _sessions.removeAt(idx);
    if (removed.connectionId != null) {
      sendToConnection(
        removed.connectionId!,
        const WireMessage(MsgType.roomClosed, {
          'reason': 'You were removed from the room by the host.',
        }),
      );
      _connToPlayerId.remove(removed.connectionId);
    }
    _reindexSeats();
    _broadcastRoomState();
  }

  void _handleReorderSeat(String playerId, String? targetId, int? newIndex) {
    if (isMatchInProgress || !_isHost(playerId) || targetId == null || newIndex == null) {
      return;
    }
    final oldIdx = _sessions.indexWhere((s) => s.playerId == targetId);
    if (oldIdx < 0) return;
    final clamped = newIndex.clamp(0, _sessions.length - 1);
    final item = _sessions.removeAt(oldIdx);
    _sessions.insert(clamped, item);
    _reindexSeats();
    _broadcastRoomState();
  }

  /// Adds an AI bot seat (host-only via message, or directly for offline Play With Bots).
  bool addBotSeat(BotDifficulty difficulty) {
    if (isMatchInProgress) return false;
    if (_sessions.length >= _config.maxPlayers || _sessions.length >= 7) {
      return false;
    }
    final idx = _botSeq++;
    final botId = 'bot_${idx + 1}_${_rng.nextInt(9999)}';
    final name = BotDecisionEngine.botNames[idx % BotDecisionEngine.botNames.length];
    final avatarNum = ((idx + 2) % 12) + 1;
    final avatarId = 'avatar_${avatarNum.toString().padLeft(2, '0')}';

    _sessions.add(
      _PlayerSession(
        playerId: botId,
        sessionToken: 'bot_tok_$botId',
        info: LobbyPlayerInfo(
          id: botId,
          seatIndex: _sessions.length,
          name: name,
          avatarId: avatarId,
          isHost: false,
          isReady: true,
          connected: true,
          clientType: 'bot',
          isBot: true,
          botDifficulty: difficulty,
        ),
      ),
    );
    _broadcastRoomState();
    return true;
  }

  void _handleAddBot(String playerId, BotDifficulty difficulty) {
    if (!_isHost(playerId)) return;
    addBotSeat(difficulty);
  }

  void _handleStartMatch(String playerId, {required bool isRematch}) {
    if (!_isHost(playerId)) return;
    if (_sessions.length < 2) return;
    if (isMatchInProgress) return;

    if (isRematch) {
      _dealerIndex = (_dealerIndex + 1) % _sessions.length;
    }
    _matchNumber++;
    final seeds = _sessions
        .map(
          (s) => LobbyPlayerSeed(
            id: s.playerId,
            name: s.info.name,
            avatarId: s.info.avatarId,
            isHost: s.info.isHost,
            isBot: s.info.isBot,
            connected: s.info.connected,
          ),
        )
        .toList();

    _botMemory.reset();
    _matchState = _engine.startMatch(
      matchId: '${roomCode}_m$_matchNumber',
      roomCode: roomCode,
      seeds: seeds,
      config: _config,
      dealerIndex: _dealerIndex,
      random: _rng,
    );

    _persistSnapshot();
    if (_matchState!.isManualCardSelection) {
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _armBotTurnIfNeeded();
      return;
    }

    _armTurnTimer();
    _broadcastRoomState();
    _broadcastMatchState();
    _armBotTurnIfNeeded();
  }

  void _handlePlayCard(
    String connectionId,
    String playerId,
    String cardId,
    String? actionId,
  ) {
    if (_matchState == null) {
      sendToConnection(
        connectionId,
        WireMessage(MsgType.actionRejected, {
          'actionId': actionId,
          'errorCode': 'NO_ACTIVE_MATCH',
          'message': 'No active match.',
        }),
      );
      return;
    }

    final result = _engine.playCard(
      _matchState!,
      playerId,
      cardId,
      actionId: actionId,
      random: _rng,
      deferResolution: useDeferredResolution,
    );

    if (!result.isSuccess) {
      sendToConnection(
        connectionId,
        WireMessage(MsgType.actionRejected, {
          'actionId': actionId,
          'errorCode': result.errorCode ?? 'INVALID_MOVE',
          'message': result.errorMessage ?? 'Invalid move.',
        }),
      );
      return;
    }

    _onStateTransitioned(result.state!);
  }

  void _handleSelectManualCard(
    String connectionId,
    String playerId,
    String? selectionId,
    int slotIndex,
    String? actionId,
  ) {
    if (_matchState == null) return;
    final res = _engine.selectManualCard(
      _matchState!,
      playerId,
      slotIndex,
      selectionId: selectionId,
      actionId: actionId,
    );
    if (!res.isSuccess) {
      sendToConnection(
        connectionId,
        WireMessage(MsgType.actionRejected, {
          'actionId': actionId,
          'errorCode': res.errorCode ?? 'INVALID_SELECTION',
          'message': res.errorMessage ?? 'Invalid card selection.',
        }),
      );
      return;
    }
    _onStateTransitioned(res.state!);
  }

  void _handleRequestCard(
    String connectionId,
    String playerId,
    String targetPlayerId,
  ) {
    if (_matchState == null) return;
    final res = _engine.createCardRequest(
      _matchState!,
      requesterId: playerId,
      targetId: targetPlayerId,
    );
    if (!res.isSuccess) {
      sendToConnection(
        connectionId,
        WireMessage(MsgType.actionRejected, {
          'errorCode': res.errorCode ?? 'REQUEST_FAILED',
          'message': res.errorMessage ?? 'Could not request card.',
        }),
      );
      return;
    }
    _matchState = res.state!;
    _persistSnapshot();
    _broadcastMatchState();

    // If target is an AI bot, schedule a logical bot response!
    final targetSession = _findSession(targetPlayerId);
    final req = _matchState!.activeCardRequests.last;
    if (targetSession != null && targetSession.info.isBot) {
      Timer(botThinkDuration, () {
        final cur = _matchState;
        if (cur == null) return;
        if (!cur.activeCardRequests.any((r) => r.requestId == req.requestId)) {
          return;
        }
        final botPlayer = cur.players
            .where((p) => p.id == targetPlayerId)
            .firstOrNull;
        if (botPlayer == null || !botPlayer.isActive) return;
        // Logical AI decision for Give All vs Do Not Give:
        // Giving ALL cards immediately makes the bot SAFE, so bots with big hands
        // gladly accept, while bots with very few cards or grudge against a Thulla giver
        // may decline to keep playing.
        final handLen = botPlayer.hand.length;
        final gaveMeThulla =
            _botMemory.receivedThullaFrom(targetPlayerId, playerId);
        var acceptChance = handLen >= 6 ? 0.75 : (handLen >= 3 ? 0.45 : 0.25);
        if (gaveMeThulla) acceptChance *= 0.5;
        final shouldAccept = handLen > 0 && _rng.nextDouble() < acceptChance;
        final resp = _engine.respondToCardRequest(
          cur,
          responderId: targetPlayerId,
          requestId: req.requestId,
          accept: shouldAccept,
          random: _rng,
        );
        if (resp.isSuccess) {
          _onStateTransitioned(resp.state!);
        }
      });
    }
  }

  void _handleRespondCardRequest(
    String connectionId,
    String playerId,
    String requestId,
    bool accept,
  ) {
    if (_matchState == null) return;
    final res = _engine.respondToCardRequest(
      _matchState!,
      responderId: playerId,
      requestId: requestId,
      accept: accept,
      random: _rng,
    );
    if (!res.isSuccess) {
      sendToConnection(
        connectionId,
        WireMessage(MsgType.actionRejected, {
          'errorCode': res.errorCode ?? 'RESPONSE_FAILED',
          'message': res.errorMessage ?? 'Could not respond to request.',
        }),
      );
      return;
    }
    _onStateTransitioned(res.state!);
  }

  void _onStateTransitioned(MatchState nextState) {
    // Update public bot table memory whenever a new card lands on the table
    if (nextState.currentTrick.isNotEmpty && nextState.ledSuit != null) {
      final lastPlay = nextState.currentTrick.last;
      if (_matchState == null ||
          _matchState!.currentTrick.length != nextState.currentTrick.length) {
        _botMemory.recordCardPlayed(
          playerId: lastPlay.playerId,
          card: lastPlay.card,
          ledSuit: nextState.ledSuit!,
          isOffSuit: lastPlay.isOffSuit,
        );
      }
    }

    _matchState = nextState;
    _persistSnapshot();
    _broadcastMatchState();

    if (_matchState!.phase == GamePhase.matchCompleted) {
      _recordSessionScores(_matchState!);
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _cancelBotTimer();
      _broadcastRoomState();
      return;
    }

    if (_matchState!.isResolvingTrick) {
      _cancelTurnTimer();
      _cancelBotTimer();
      _armResolutionTimerIfNeeded();
      return;
    }

    if (_matchState!.isManualCardSelection) {
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _armBotTurnIfNeeded();
      return;
    }

    _armTurnTimer();
    final nextP = _matchState!.playerById(_matchState!.currentTurnPlayerId);
    if (nextP.isBot) {
      _armBotTurnIfNeeded();
    } else if (!nextP.connected &&
        _config.disconnectPolicy == DisconnectPolicy.autoPlay) {
      Future<void>.delayed(
        const Duration(milliseconds: 600),
        () => _triggerAutoPlay(nextP.id),
      );
    }
  }

  void _recordSessionScores(MatchState completed) {
    if (_lastScoredMatchId == completed.matchId) return;
    _lastScoredMatchId = completed.matchId;
    for (final p in completed.players) {
      final prev = _sessionScores[p.id] ??
          SessionPlayerScore(
            playerId: p.id,
            name: p.name,
            avatarId: p.avatarId,
          );
      _sessionScores[p.id] = prev.copyWith(
        name: p.name,
        avatarId: p.avatarId,
        matchesPlayed: prev.matchesPlayed + 1,
        wins: prev.wins + (p.finishPosition == 1 ? 1 : 0),
        bhabhis: prev.bhabhis + (p.isBhabhi ? 1 : 0),
        thullasGiven: prev.thullasGiven + p.stats.thullasGiven,
      );
    }
  }

  void _armBotTurnIfNeeded() {
    _cancelBotTimer();
    final state = _matchState;
    if (state == null || state.isResolvingTrick) {
      return;
    }

    // 1. Handle Bot Manual Card Selection in final stage (clear visible delay!)
    if (state.isManualCardSelection) {
      final pending = state.pendingCardSelection!;
      final pickerId = pending.pickerPlayerId;
      final session = _findSession(pickerId);
      if (session == null || !session.info.isBot) return;

      final expectedSelId = pending.selectionId;
      _botTimer = Timer(botManualPickDuration, () {
        final cur = _matchState;
        if (cur == null ||
            !cur.isManualCardSelection ||
            cur.pendingCardSelection?.selectionId != expectedSelId) {
          return;
        }
        final count = cur.pendingCardSelection!.availableCount;
        if (count <= 0) return;
        final slot = _rng.nextInt(count);
        final res = _engine.selectManualCard(
          cur,
          pickerId,
          slot,
          selectionId: expectedSelId,
          actionId: 'bot_sel_${pickerId}_$expectedSelId',
        );
        if (res.isSuccess) {
          _onStateTransitioned(res.state!);
        }
      });
      return;
    }

    if (!state.phase.isPlayablePhase) {
      return;
    }
    final curId = state.currentTurnPlayerId;
    final session = _findSession(curId);
    if (session == null || !session.info.isBot) return;

    final expectedTurnId = state.turnId;
    final difficulty = session.info.botDifficulty ?? BotDifficulty.medium;
    _botTimer = Timer(botThinkDuration, () {
      var cur = _matchState;
      if (cur == null ||
          !cur.phase.isPlayablePhase ||
          cur.isResolvingTrick ||
          cur.turnId != expectedTurnId ||
          cur.currentTurnPlayerId != curId) {
        return;
      }

      // Logical occasional bot "Ask for Card" when bot has a big hand and no pending request
      final botPlayer = cur.playerById(curId);
      if (botPlayer.hand.length >= 7 &&
          cur.activeCardRequests.isEmpty &&
          _rng.nextDouble() < 0.08) {
        final targets = cur.players
            .where((p) => p.id != curId && p.isActive && p.hand.length >= 2)
            .toList();
        if (targets.isNotEmpty) {
          final target = targets[_rng.nextInt(targets.length)];
          final reqRes = _engine.createCardRequest(
            cur,
            requesterId: curId,
            targetId: target.id,
          );
          if (reqRes.isSuccess) {
            cur = reqRes.state!;
            _matchState = cur;
            _broadcastMatchState();
          }
        }
      }

      // Strictly project only the bot's own view (zero hidden card access!)
      final botView = _engine.projectForPlayer(cur, curId);
      final chosenCardId = _botAi.chooseCard(
        botView,
        difficulty,
        memory: _botMemory,
        random: _rng,
      );
      final res = _engine.playCard(
        cur,
        curId,
        chosenCardId,
        actionId: 'bot_${curId}_t$expectedTurnId',
        random: _rng,
        deferResolution: useDeferredResolution,
      );
      if (res.isSuccess) {
        _onStateTransitioned(res.state!);
      }
    });
  }

  void _maybeEmitBotThullaReaction({
    required String giverId,
    required String receiverId,
    required int cardCount,
  }) {
    final giver = _findSession(giverId);
    final receiver = _findSession(receiverId);
    if (giver != null && giver.info.isBot && _rng.nextDouble() < 0.70) {
      const giverLines = ['Gotcha!', 'Take My Cards!', 'Too Easy!'];
      const giverGifs = [
        'gif:laugh_tears',
        'gif:laugh_rofl',
        'gif:laugh_grin',
        'gif:cool',
        'gif:fire',
      ];
      final useGif = _rng.nextDouble() < 0.75;
      _handleEmote(giverId, {
        if (useGif) 'emoteId': giverGifs[_rng.nextInt(giverGifs.length)],
        if (!useGif) 'text': giverLines[_rng.nextInt(giverLines.length)],
      });
    } else if (receiver != null &&
        receiver.info.isBot &&
        cardCount >= 3 &&
        _rng.nextDouble() < 0.70) {
      const recvGifs = [
        'gif:crying_loud',
        'gif:crying_tear',
        'gif:frustrated_steam',
        'gif:frustrated_rage',
        'gif:shocked',
      ];
      _handleEmote(receiverId, {
        'emoteId': recvGifs[_rng.nextInt(recvGifs.length)],
      });
    }
  }

  void _cancelBotTimer() {
    _botTimer?.cancel();
    _botTimer = null;
  }

  void _armResolutionTimerIfNeeded() {
    _cancelResolutionTimer();
    final state = _matchState;
    if (state == null || state.phase == GamePhase.matchPaused) return;
    final pending = state.pendingResolution;
    if (pending == null) return;

    final expectedResId = pending.resolutionId;
    final expectedStage = pending.stage;

    if (expectedStage == ResolutionStage.displaying) {
      final delay = pending.isThulla
          ? thullaDisplayDuration
          : normalTrickDisplayDuration;
      _resolutionTimer = Timer(delay, () {
        final cur = _matchState;
        if (cur == null ||
            cur.phase == GamePhase.matchPaused ||
            cur.pendingResolution?.resolutionId != expectedResId ||
            cur.pendingResolution?.stage != ResolutionStage.displaying) {
          return;
        }
        final collectingState = _engine.advanceResolutionToCollecting(cur);
        _onStateTransitioned(collectingState);
      });
    } else if (expectedStage == ResolutionStage.collecting) {
      _resolutionTimer = Timer(trickCollectDuration, () {
        final cur = _matchState;
        if (cur == null ||
            cur.phase == GamePhase.matchPaused ||
            cur.pendingResolution?.resolutionId != expectedResId ||
            cur.pendingResolution?.stage != ResolutionStage.collecting) {
          return;
        }
        final pendingNow = cur.pendingResolution;
        if (pendingNow != null && cur.ledSuit != null) {
          if (pendingNow.isThulla &&
              pendingNow.thullaActorPlayerId != null &&
              pendingNow.thullaTargetPlayerId != null &&
              pendingNow.thullaCard != null) {
            _botMemory.recordThullaPickup(
              giverPlayerId: pendingNow.thullaActorPlayerId!,
              receiverPlayerId: pendingNow.thullaTargetPlayerId!,
              thullaCard: pendingNow.thullaCard!,
              ledSuit: cur.ledSuit!,
              trick: cur.currentTrick,
              trickNumber: cur.trickNumber,
            );
            _maybeEmitBotThullaReaction(
              giverId: pendingNow.thullaActorPlayerId!,
              receiverId: pendingNow.thullaTargetPlayerId!,
              cardCount: cur.currentTrick.length,
            );
          } else if (!pendingNow.isThulla) {
            _botMemory.recordCleanTrickDiscarded(cur.currentTrick);
          }
        }
        final committed = _engine.commitTrickResolution(
          cur,
          random: _rng,
          allowManualSelection: true,
        );
        if (committed.isSuccess) {
          _onStateTransitioned(committed.state!);
        }
      });
    }
  }

  void _cancelResolutionTimer() {
    _resolutionTimer?.cancel();
    _resolutionTimer = null;
  }

  void _handleEmote(String playerId, Map<String, dynamic> payload) {
    final msg = WireMessage(MsgType.emoteBroadcast, {
      'playerId': playerId,
      'emoteId': payload['emoteId'],
      'text': payload['text'],
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    for (final s in _sessions) {
      if (s.connectionId != null) {
        sendToConnection(s.connectionId!, msg);
      }
    }
  }

  void _handlePauseToggle(String playerId) {
    if (!_isHost(playerId) || _matchState == null) return;
    if (_matchState!.phase == GamePhase.matchPaused) {
      _matchState = _engine.resumeMatch(_matchState!);
      if (_matchState!.isResolvingTrick) {
        _armResolutionTimerIfNeeded();
      } else {
        if (_matchState!.isManualCardSelection) {
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _armBotTurnIfNeeded();
      return;
    }

    _armTurnTimer();
        _armBotTurnIfNeeded();
      }
    } else if (_matchState!.phase.isPlayablePhase ||
        _matchState!.isResolvingTrick) {
      _cancelTurnTimer();
      _cancelResolutionTimer();
      _cancelBotTimer();
      _matchState = _engine.pauseMatch(_matchState!, 'Paused by host.');
    }
    _persistSnapshot();
    _broadcastMatchState();
  }

  void _handleLeave(String connectionId, String playerId) {
    if (isMatchInProgress) {
      // During match, treat leave as disconnect so cards are never silently discarded
      handleDisconnect(connectionId);
      return;
    }
    _connToPlayerId.remove(connectionId);
    final idx = _sessions.indexWhere((s) => s.playerId == playerId);
    if (idx < 0) return;
    final wasHost = _sessions[idx].info.isHost;
    _sessions.removeAt(idx);
    if (wasHost) {
      closeRoom('Host closed the room.');
      return;
    }
    _reindexSeats();
    _broadcastRoomState();
  }

  void closeRoom(String reason) {
    _cancelTurnTimer();
    _cancelResolutionTimer();
    _cancelBotTimer();
    for (final s in _sessions) {
      if (s.connectionId != null) {
        sendToConnection(
          s.connectionId!,
          WireMessage(MsgType.roomClosed, {'reason': reason}),
        );
      }
    }
    _sessions.clear();
    _connToPlayerId.clear();
    _matchState = null;
  }

  /// Export full authoritative room + match snapshot for host crash recovery.
  Map<String, dynamic> exportHostSnapshot() => {
        'roomCode': roomCode,
        'config': _config.toJson(),
        'dealerIndex': _dealerIndex,
        'matchNumber': _matchNumber,
        'sessions': _sessions
            .map((s) => {
                  'playerId': s.playerId,
                  'sessionToken': s.sessionToken,
                  'info': s.info.toJson(),
                })
            .toList(),
        if (_matchState != null) 'matchState': _matchState!.toJson(),
      };

  /// Restore host state from a previously saved snapshot.
  void restoreHostSnapshot(Map<String, dynamic> snap) {
    _config = RuleConfig.fromJson(snap['config'] as Map<String, dynamic>);
    _dealerIndex = (snap['dealerIndex'] as int?) ?? 0;
    _matchNumber = (snap['matchNumber'] as int?) ?? 0;
    _sessions.clear();
    for (final raw in (snap['sessions'] as List<dynamic>? ?? const [])) {
      final m = raw as Map<String, dynamic>;
      final info = LobbyPlayerInfo.fromJson(m['info'] as Map<String, dynamic>)
          .copyWith(connected: false);
      _sessions.add(
        _PlayerSession(
          playerId: m['playerId'] as String,
          sessionToken: m['sessionToken'] as String,
          info: info,
        ),
      );
    }
    if (snap['matchState'] != null) {
      _matchState =
          MatchState.fromJson(snap['matchState'] as Map<String, dynamic>);
      if (_matchState!.phase.isPlayablePhase) {
        _matchState = _engine.pauseMatch(
          _matchState!,
          'Host restarted. Waiting for players to reconnect...',
        );
      }
    }
  }

  void _armTurnTimer() {
    _cancelTurnTimer();
    final sec = _config.turnTimerSeconds;
    if (sec <= 0 || _matchState == null || !_matchState!.phase.isPlayablePhase) {
      return;
    }
    final expectedTurnId = _matchState!.turnId;
    final expectedPlayerId = _matchState!.currentTurnPlayerId;
    _turnTimer = Timer(Duration(seconds: sec), () {
      if (_matchState == null) return;
      if (!_matchState!.phase.isPlayablePhase) return;
      if (_matchState!.turnId != expectedTurnId) return;
      _triggerAutoPlay(expectedPlayerId);
    });
  }

  void _triggerAutoPlay(String playerId) {
    if (_matchState == null || !_matchState!.phase.isPlayablePhase) return;
    if (_matchState!.currentTurnPlayerId != playerId) return;
    final cardId = _engine.chooseAutoPlayCardId(_matchState!, playerId);
    final result = _engine.playCard(
      _matchState!,
      playerId,
      cardId,
      actionId: 'auto_${_matchState!.turnId}',
      random: _rng,
      deferResolution: useDeferredResolution,
    );
    if (result.isSuccess) {
      _onStateTransitioned(result.state!);
    }
  }

  void _cancelTurnTimer() {
    _turnTimer?.cancel();
    _turnTimer = null;
  }

  void _persistSnapshot() {
    onSnapshotChanged?.call(exportHostSnapshot());
  }

  void _broadcastRoomState() {
    final snap = buildRoomSnapshot().toJson();
    final msg = WireMessage(MsgType.roomState, snap);
    for (final s in _sessions) {
      if (s.connectionId != null) {
        sendToConnection(s.connectionId!, msg);
      }
    }
  }

  void _broadcastMatchState() {
    if (_matchState == null) return;
    for (final s in _sessions) {
      if (s.connectionId != null) {
        final view = _engine.projectForPlayer(_matchState!, s.playerId);
        sendToConnection(
          s.connectionId!,
          WireMessage(MsgType.matchState, view.toJson()),
        );
      }
    }
  }

  void _sendFullStateToPlayer(String playerId) {
    final s = _findSession(playerId);
    if (s == null || s.connectionId == null) return;
    sendToConnection(
      s.connectionId!,
      WireMessage(MsgType.roomState, buildRoomSnapshot().toJson()),
    );
    if (_matchState != null) {
      final view = _engine.projectForPlayer(_matchState!, playerId);
      sendToConnection(
        s.connectionId!,
        WireMessage(MsgType.matchState, view.toJson()),
      );
    }
  }

  void _reindexSeats() {
    for (var i = 0; i < _sessions.length; i++) {
      _sessions[i].info = _sessions[i].info.copyWith(seatIndex: i);
    }
  }

  _PlayerSession? _findSession(String playerId) =>
      _sessions.where((s) => s.playerId == playerId).firstOrNull;

  bool _isHost(String playerId) =>
      _sessions.any((s) => s.playerId == playerId && s.info.isHost);

  void dispose() {
    _cancelTurnTimer();
    _cancelResolutionTimer();
    _cancelBotTimer();
  }
}
