import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/rfid_service.dart';
import '../models/tag_model.dart';
import 'rfid_provider.dart';

class InventoryState {
  final bool isRunning;
  final int totalReads;
  final int uniqueTags;
  final double readRate;
  final Duration readTime;
  final int batteryLevel;
  final List<TagModel> tags;
  final String? error;

  InventoryState({
    this.isRunning    = false,
    this.totalReads   = 0,
    this.uniqueTags   = 0,
    this.readRate     = 0.0,
    this.readTime     = Duration.zero,
    this.batteryLevel = -1,
    this.tags         = const [],
    this.error,
  });

  InventoryState copyWith({
    bool? isRunning,
    int? totalReads,
    int? uniqueTags,
    double? readRate,
    Duration? readTime,
    int? batteryLevel,
    List<TagModel>? tags,
    String? error,
    bool clearError = false,
  }) {
    return InventoryState(
      isRunning:    isRunning    ?? this.isRunning,
      totalReads:   totalReads   ?? this.totalReads,
      uniqueTags:   uniqueTags   ?? this.uniqueTags,
      readRate:     readRate     ?? this.readRate,
      readTime:     readTime     ?? this.readTime,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      tags:         tags         ?? this.tags,
      error:        clearError   ? null : error ?? this.error,
    );
  }
}

class InventoryNotifier extends StateNotifier<InventoryState> {
  final RfidService _rfidService;

  StreamSubscription? _tagSubscription;
  Timer? _timerTick;
  DateTime? _startTime;
  int _readsInLastSecond = 0;
  String _currentMemoryBank = 'NONE';

  InventoryNotifier(this._rfidService) : super(InventoryState());

  // ── Batterie ──
  Future<void> refreshBattery() async {
    try {
      final level = await _rfidService.getBatteryLevel();
      state = state.copyWith(batteryLevel: level);
    } catch (_) {}
  }

  // ── Configurer banque mémoire ──
  Future<void> configureMemoryBank(String memoryBank) async {
    _currentMemoryBank = memoryBank;
    try {
      await _rfidService.configureMemoryBank(memoryBank);
    } catch (_) {}
  }

  // ── Démarrer inventaire ──
  Future<void> startInventory() async {
    if (state.isRunning) return;

    // ── 1. Annuler tout résidu ──
    _stopInternals();

    // ── 2. Mettre l'état à jour ──
    state = state.copyWith(
      isRunning:  true,
      totalReads: 0,
      uniqueTags: 0,
      readRate:   0.0,
      readTime:   Duration.zero,
      tags:       [],
      clearError: true,
    );

    // ── 3. Écouter le stream AVANT de démarrer ──
    _tagSubscription = _rfidService.tagStream.listen(
          (event) {
        if (!state.isRunning) return;
        if (event is Map) {
          if (event['event'] == 'tag') {
            _onTagReceived(
              tagId:          event['tagId'] as String,
              rssi:           (event['rssi'] as num).toDouble(),
              memoryBankData: event['memoryBankData'] as String? ?? '',
              tidData:        event['tidData'] as String? ?? '',
            );
          } else if (event['event'] == 'disconnected') {
            _onDisconnected();
          }
        }
      },
      onError: (e) {
        state = state.copyWith(
          error:     'Erreur stream: $e',
          isRunning: false,
        );
      },
    );

    // ── 4. Démarrer le SDK ──
    try {
      await _rfidService.startInventory();
    } catch (e) {
      _stopInternals();
      state = state.copyWith(
        isRunning: false,
        error:     'Erreur démarrage: $e',
      );
      return;
    }

    // ── 5. Démarrer le timer ──
    _startTime         = DateTime.now();
    _readsInLastSecond = 0;
    _timerTick = Timer.periodic(const Duration(seconds: 1), (_) {
      _onTimerTick();
    });
  }

  // ── Arrêter inventaire ──
  Future<void> stopInventory() async {
    if (!state.isRunning) return;

    // ── 1. Mettre isRunning à false IMMÉDIATEMENT ──
    state = state.copyWith(isRunning: false);

    // ── 2. Annuler stream + timer ──
    _stopInternals();

    // ── 3. Dire au SDK de stopper ──
    try {
      await _rfidService.stopInventory();
    } catch (_) {}
  }

  // ── Reset ──
  void reset() {
    _stopInternals();
    state = InventoryState(batteryLevel: state.batteryLevel);
  }

  // ── Tag reçu ──
  void _onTagReceived({
    required String tagId,
    required double rssi,
    String memoryBankData = '',
    String tidData = '',
  }) {
    if (!state.isRunning) return;

    final currentTags = List<TagModel>.from(state.tags);
    final index = currentTags.indexWhere((t) => t.epc == tagId);

    if (index == -1) {
      currentTags.add(TagModel(
        epc:            tagId,
        count:          1,
        rssi:           rssi,
        memoryBankData: memoryBankData,
        tidData:        tidData,
      ));
    } else {
      currentTags[index] = currentTags[index].copyWithNewRead(
        rssi,
        memoryBankData: memoryBankData,
        tidData:        tidData,
      );
    }

    _readsInLastSecond++;

    state = state.copyWith(
      tags:       currentTags,
      totalReads: state.totalReads + 1,
      uniqueTags: currentTags.length,
    );
  }

  void _onTimerTick() {
    if (!state.isRunning) return;
    final elapsed = DateTime.now().difference(_startTime!);
    state = state.copyWith(
      readTime: elapsed,
      readRate: _readsInLastSecond.toDouble(),
    );
    _readsInLastSecond = 0;
  }

  void _onDisconnected() {
    _stopInternals();
    state = state.copyWith(
      isRunning: false,
      error:     'Lecteur déconnecté',
    );
  }

  void _stopInternals() {
    _timerTick?.cancel();
    _timerTick = null;
    _tagSubscription?.cancel();
    _tagSubscription = null;
    _readsInLastSecond = 0;
  }

  @override
  void dispose() {
    _stopInternals();
    super.dispose();
  }
}

final inventoryProvider =
StateNotifierProvider<InventoryNotifier, InventoryState>((ref) {
  final service = ref.watch(rfidServiceProvider);
  return InventoryNotifier(service);
});