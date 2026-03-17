import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/scanner_service.dart';
import '../models/scan_result_model.dart';
import 'dart:async';

// État du scanner
class ScannerState {
  final List<ScanResultModel> scans;
  final bool isScannerEnabled;
  final bool isInitialized;
  final String? error;

  ScannerState({
    this.scans = const [],
    this.isScannerEnabled = false,
    this.isInitialized = false,
    this.error,
  });

  ScannerState copyWith({
    List<ScanResultModel>? scans,
    bool? isScannerEnabled,
    bool? isInitialized,
    String? error,
  }) {
    return ScannerState(
      scans: scans ?? this.scans,
      isScannerEnabled: isScannerEnabled ?? this.isScannerEnabled,
      isInitialized: isInitialized ?? this.isInitialized,
      error: error,
    );
  }
}

// Notifier
class ScannerNotifier extends StateNotifier<ScannerState> {
  final ScannerService _scannerService;
  StreamSubscription<dynamic>? _scanSubscription; // ← dynamic

  ScannerNotifier(this._scannerService) : super(ScannerState()) {
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _scannerService.initialize();
      state = state.copyWith(isInitialized: true);
      _listenToScans();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  void _listenToScans() {
    _scanSubscription = _scannerService.scanStream.listen((result) {
      final scanResult = ScanResultModel.fromRaw(
        result.data,        // ← accès direct au champ
        type: result.labelType, // ← accès direct au champ
      );

      state = state.copyWith(
        scans: [...state.scans, scanResult],
      );
    });
  }

  Future<void> toggleScanner() async {
    try {
      if (state.isScannerEnabled) {
        await _scannerService.disableScanner();
        state = state.copyWith(isScannerEnabled: false);
      } else {
        await _scannerService.enableScanner();
        state = state.copyWith(isScannerEnabled: true);
      }
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  void clearScans() {
    state = state.copyWith(scans: []);
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    super.dispose();
  }
}

// Provider du service
final scannerServiceProvider = Provider<ScannerService>((ref) {
  return ScannerService();
});

// Provider du scanner
final scannerProvider = StateNotifierProvider<ScannerNotifier, ScannerState>((ref) {
  final service = ref.watch(scannerServiceProvider);
  return ScannerNotifier(service);
});