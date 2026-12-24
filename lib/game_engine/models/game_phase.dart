enum GamePhase {
  roomCreated,
  lobbyWaiting,
  lobbyReady,
  matchInitializing,
  shuffling,
  dealing,
  openingTrick,
  waitingForPlayerAction,
  validatingMove,
  cardPlayed,
  cleanTrickResolution,
  collectingTrick,
  thullaResolution,
  cardPickup,
  playerFinished,
  nextTrick,
  finalTwoShowdown,
  manualCardSelection,
  matchPaused,
  matchCompleted,
  rematchWaiting,
  roomClosed;

  static GamePhase fromName(String name) => GamePhase.values.firstWhere(
        (e) => e.name == name,
        orElse: () => GamePhase.lobbyWaiting,
      );

  bool get isPlayablePhase =>
      this == GamePhase.openingTrick ||
      this == GamePhase.waitingForPlayerAction ||
      this == GamePhase.finalTwoShowdown;
}
