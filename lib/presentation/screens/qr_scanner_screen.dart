import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/app_controller.dart';
import '../themes/game_theme.dart';
import '../widgets/game_widgets.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  late MobileScannerController _controller;
  int _scannerInstanceId = 0;
  bool _handled = false;
  bool _restarting = false;
  String? _statusMessage;

  MobileScannerController _createController() => MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
        formats: const [BarcodeFormat.qrCode],
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = _createController();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_handled && !_controller.value.isRunning) {
          unawaited(_restartScanner());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_controller.stop());
    }
  }

  Future<void> _restartScanner() async {
    if (_restarting || !mounted) return;
    setState(() {
      _restarting = true;
      _statusMessage = null;
    });
    final previous = _controller;
    try {
      await previous.stop();
    } catch (_) {}
    try {
      await previous.dispose();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _controller = _createController();
      _scannerInstanceId++;
      _restarting = false;
    });
  }

  String _describeError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Camera permission was denied. Please allow camera access in your device settings and try again.';
      case MobileScannerErrorCode.unsupported:
        return 'Camera QR scanning is not supported on this device. You can still join using the Room Code and Host IP.';
      case MobileScannerErrorCode.controllerAlreadyInitialized:
        return 'Camera is already running. Tap Retry Camera to reset the scanner.';
      case MobileScannerErrorCode.controllerUninitialized:
        return 'Camera is still initializing. Tap Retry Camera if it does not open.';
      case MobileScannerErrorCode.controllerDisposed:
        return 'Scanner was closed unexpectedly. Please reopen the QR scanner.';
      case MobileScannerErrorCode.genericError:
        final details = error.errorDetails?.message;
        if (details != null && details.trim().isNotEmpty) {
          return 'Unable to start camera: ${details.trim()}';
        }
        return 'Unable to open the camera. Close other apps using the camera, check camera permission, and tap Retry Camera.';
    }
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw == null || raw.isEmpty) continue;

      final parsed = AppController.parseJoinUrl(raw);
      final onlineCode = AppController.parseOnlineRoomCode(raw);
      if (parsed != null || onlineCode != null) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }

      if (mounted) {
        setState(() {
          _statusMessage =
              'Invalid QR code. Scan the QR code shown on the host screen.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            key: ValueKey(_scannerInstanceId),
            controller: _controller,
            onDetect: _onBarcodeDetect,
            errorBuilder: (context, error, child) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_rounded,
                        color: Color(0xFFFF8A80),
                        size: 52,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _describeError(error),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      GlossyGameButton(
                        label: _restarting ? 'Retrying...' : 'Retry Camera',
                        icon: Icons.refresh,
                        style: GlossyButtonStyle.gold,
                        height: 42,
                        minWidth: 160,
                        fontSize: 14,
                        enabled: !_restarting,
                        onPressed: _restartScanner,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      GlossyGameButton(
                        label: 'Cancel',
                        icon: Icons.close,
                        style: GlossyButtonStyle.red,
                        height: 40,
                        minWidth: 100,
                        fontSize: 15,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                      const OutlinedGameText(
                        'SCAN HOST QR CODE',
                        fontSize: 20,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    border: Border.all(color: GameColors.turnGlow, width: 4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.all(16),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: _statusMessage != null
                        ? const Color(0xDD8E1B1B)
                        : Colors.black87,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _statusMessage ??
                        'Point your camera at the QR code shown on the host phone.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
