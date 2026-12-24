enum FinalTwoDrawSource {
  opponentHand,
  discardPile;

  static FinalTwoDrawSource fromName(String name) =>
      FinalTwoDrawSource.values.firstWhere(
        (e) => e.name == name,
        orElse: () => FinalTwoDrawSource.opponentHand,
      );
}

enum DisconnectPolicy {
  pauseAndWait,
  autoPlay,
  abandonMatch;

  static DisconnectPolicy fromName(String name) =>
      DisconnectPolicy.values.firstWhere(
        (e) => e.name == name,
        orElse: () => DisconnectPolicy.pauseAndWait,
      );
}

enum HandSortMode {
  bySuit,
  byRank,
  manual;

  static HandSortMode fromName(String name) => HandSortMode.values.firstWhere(
        (e) => e.name == name,
        orElse: () => HandSortMode.bySuit,
      );
}

class RuleConfig {
  const RuleConfig({
    this.maxPlayers = 4,
    this.firstTurnPickup = false,
    this.emptyHandPowerPickup = false,
    this.finalTwoDrawSource = FinalTwoDrawSource.opponentHand,
    this.doubleDeck = false,
    this.turnTimerSeconds = 0,
    this.disconnectPolicy = DisconnectPolicy.pauseAndWait,
    this.tableTheme = 'table_backyard',
  });

  final int maxPlayers;
  final bool firstTurnPickup;
  final bool emptyHandPowerPickup;
  final FinalTwoDrawSource finalTwoDrawSource;
  final bool doubleDeck;

  /// 0 = unlimited, or 15, 30, 60.
  final int turnTimerSeconds;
  final DisconnectPolicy disconnectPolicy;
  final String tableTheme;

  /// Double deck is only active when configured and >= 6 players (or explicitly enabled).
  bool effectiveDoubleDeck(int playerCount) => doubleDeck && playerCount >= 6;

  RuleConfig copyWith({
    int? maxPlayers,
    bool? firstTurnPickup,
    bool? emptyHandPowerPickup,
    FinalTwoDrawSource? finalTwoDrawSource,
    bool? doubleDeck,
    int? turnTimerSeconds,
    DisconnectPolicy? disconnectPolicy,
    String? tableTheme,
  }) {
    return RuleConfig(
      maxPlayers: (maxPlayers ?? this.maxPlayers).clamp(2, 7),
      firstTurnPickup: firstTurnPickup ?? this.firstTurnPickup,
      emptyHandPowerPickup: emptyHandPowerPickup ?? this.emptyHandPowerPickup,
      finalTwoDrawSource: finalTwoDrawSource ?? this.finalTwoDrawSource,
      doubleDeck: doubleDeck ?? this.doubleDeck,
      turnTimerSeconds: turnTimerSeconds ?? this.turnTimerSeconds,
      disconnectPolicy: disconnectPolicy ?? this.disconnectPolicy,
      tableTheme: tableTheme ?? this.tableTheme,
    );
  }

  Map<String, dynamic> toJson() => {
        'maxPlayers': maxPlayers,
        'firstTurnPickup': firstTurnPickup,
        'emptyHandPowerPickup': emptyHandPowerPickup,
        'finalTwoDrawSource': finalTwoDrawSource.name,
        'doubleDeck': doubleDeck,
        'turnTimerSeconds': turnTimerSeconds,
        'disconnectPolicy': disconnectPolicy.name,
        'tableTheme': tableTheme,
      };

  factory RuleConfig.fromJson(Map<String, dynamic> json) => RuleConfig(
        maxPlayers: ((json['maxPlayers'] as int?) ?? 4).clamp(2, 7),
        firstTurnPickup: (json['firstTurnPickup'] as bool?) ?? false,
        emptyHandPowerPickup: (json['emptyHandPowerPickup'] as bool?) ?? false,
        finalTwoDrawSource: FinalTwoDrawSource.fromName(
          (json['finalTwoDrawSource'] as String?) ?? 'opponentHand',
        ),
        doubleDeck: (json['doubleDeck'] as bool?) ?? false,
        turnTimerSeconds: (json['turnTimerSeconds'] as int?) ?? 0,
        disconnectPolicy: DisconnectPolicy.fromName(
          (json['disconnectPolicy'] as String?) ?? 'pauseAndWait',
        ),
        tableTheme: (json['tableTheme'] as String?) ?? 'table_backyard',
      );
}
