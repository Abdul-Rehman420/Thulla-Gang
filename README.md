# Thulla Master — Offline LAN Multiplayer Card Game

A complete, production-quality, 100% offline **Thulla / Bhabhi** multiplayer card game built with **Flutter & Dart** for private entertainment with friends and family.

## Key Highlights
- **Host Phone Acts as Server**: Embedded HTTP + WebSocket server + UDP LAN discovery inside the native Android/Desktop app.
- **Zero-Install Browser Guests**: Native host serves the complete locally bundled Flutter Web client over Wi-Fi / Mobile Hotspot (`http://<host-ip>:8080/join?room=TH4827`). Friends without the app just scan the QR code!
- **2–7 Players (Mixed Native & Browser)**: Dynamic clockwise seating for 2, 3, 4, 5, 6, and 7 players.
- **Complete Deterministic Thulla Rules Engine**: Pure Dart engine covering Ace of Spades opening protection, follow-suit validation, immediate Thulla interruption, empty-hand safety & leadership transfer, 1v1 Showdown (Winning on Power restriction, Ducking, Forced Thulla), optional Double Deck (104 cards), turn timers, and house rules.
- **Zero Commercial Clutter**: No ads, no login, no Firebase, no internet required, no cloud dependencies.

## Quick Build
Run the automated pipeline to test, compile the offline Flutter Web client, embed it inside the native app assets, and build Android Debug & Release APKs:
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_all.ps1
```

## Documentation
- [Architecture Plan](Docs/ARCHITECTURE.md)
- [Rule Decisions & Edge Cases](Docs/RULE_DECISIONS.md)
- [Network Protocol](Docs/NETWORK_PROTOCOL.md)
- [Asset Inventory](Docs/ASSET_INVENTORY.md)
- [Asset Mapping](Docs/ASSET_MAPPING.md)
- [Visual Design Analysis](Docs/VISUAL_DESIGN_ANALYSIS.md)
- [Asset Optimization Report](Docs/ASSET_OPTIMIZATION_REPORT.md)
- [Installation & User Guide](Docs/INSTALLATION_AND_USER_GUIDE.md)
