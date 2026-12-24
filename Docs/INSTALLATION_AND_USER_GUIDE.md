# Installation & Offline Multiplayer User Guide — Thulla Master

## 1. Installing on Android
1. Copy `Builds/Android/ThullaMaster-release.apk` (or `ThullaMaster-debug.apk`) to your Android phone.
2. Open the APK file and allow installation from unknown sources if prompted.
3. Launch **Thulla Master**. No account, login, or internet connection is required.

## 2. Hosting an Offline Game (Your Phone = Server)
1. **Enable Mobile Hotspot** on your Android phone (mobile data can stay OFF!) — OR connect all phones to the same Wi-Fi router.
2. Have your friends connect their phones to your hotspot / Wi-Fi.
3. Open **Thulla Master** -> tap **Create Room**.
4. Choose Max Players (**2–7**), Table Theme, and any House Rules -> tap **Create Room**.
5. Tap the **Room Code / QR** box in the Lobby to display the QR code and local URL (e.g. `http://192.168.43.1:8080/join?room=TH4827`).

## 3. Joining as a Friend
### Option A: Friends WITH the Android App
- Tap **Join Room** — the host's room appears automatically under **Nearby LAN Rooms**!
- Or tap **Scan QR** and point the camera at the host phone's QR code.
- Or enter the Room Code + Host IP:Port manually.

### Option B: Friends WITHOUT the App (Browser Guests — Android Chrome, iOS Safari, Desktop)
1. Connect to the host's hotspot / Wi-Fi.
2. Scan the host's QR code using the phone's built-in Camera app (or type the URL shown on the host screen into Chrome/Safari).
3. The complete Thulla Master web game loads directly from the host phone — **0 MB internet used, no app install needed**!
4. Pick a nickname and avatar, tap **Join Room**, and play alongside native app players with identical rules.

## 4. Troubleshooting Local Network Connectivity
- **Disable VPNs** on both host and guest devices (VPNs hijack local `192.168.x.x` routing).
- **Wi-Fi Router Client Isolation**: Some public/guest Wi-Fi routers block device-to-device traffic ("AP Isolation"). Switch to an **Android Mobile Hotspot** for guaranteed direct LAN access.
- **Multiple Local IPs**: If your device has multiple network adapters, tap **Show QR** to view alternate local URLs.
- **Browser Refresh / Wi-Fi Drop**: Simply refresh the page or tap **Reconnect** on the main menu — your seat, hand, and session token are preserved automatically.
