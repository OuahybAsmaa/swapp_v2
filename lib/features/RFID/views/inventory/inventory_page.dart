import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/inventory_provider.dart';
import 'tags_detail_page.dart';

class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({Key? key}) : super(key: key);

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  Timer? _batteryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(inventoryProvider.notifier).refreshBattery();
    });

    // Rafraîchir la batterie toutes les 30 secondes
    _batteryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      ref.read(inventoryProvider.notifier).refreshBattery();
    });
  }

  @override
  void dispose() {
    _batteryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventaire RFID'),
        backgroundColor: Colors.blue,
        actions: [
          // ── Batterie ──
          _buildBatteryWidget(state.batteryLevel),
          const SizedBox(width: 4),
          // ── Bouton navigation vers détail tags ──
          IconButton(
            icon: const Icon(Icons.list_alt, color: Colors.white),
            tooltip: 'Voir les tags',
            onPressed: state.tags.isEmpty
                ? null
                : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const TagsDetailPage(),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (state.error != null) _buildErrorBanner(state.error!),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _buildStatsGrid(state),
                  const SizedBox(height: 32),
                  _buildStartStopButton(state),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  // Widget batterie dans l'AppBar
  // ════════════════════════════════════════
  Widget _buildBatteryWidget(int level) {
    if (level == -1) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Icon(Icons.battery_unknown, color: Colors.white70, size: 22),
      );
    }

    IconData icon;
    Color color;

    if (level >= 80) {
      icon  = Icons.battery_full;
      color = Colors.greenAccent;
    } else if (level >= 50) {
      icon  = Icons.battery_5_bar;
      color = Colors.lightGreenAccent;
    } else if (level >= 20) {
      icon  = Icons.battery_3_bar;
      color = Colors.orangeAccent;
    } else {
      icon  = Icons.battery_1_bar;
      color = Colors.redAccent;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 4),
          Text(
            '$level%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  // Grille des 4 statistiques — dynamique
  // ════════════════════════════════════════
  Widget _buildStatsGrid(InventoryState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 16) / 2;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                label: 'Total Reads',
                value: '${state.totalReads}',
                icon: Icons.tag,
                color: Colors.blue,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                label: 'Unique Tags',
                value: '${state.uniqueTags}',
                icon: Icons.fiber_smart_record,
                color: Colors.green,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                label: 'Read Rate',
                value: '${state.readRate.toStringAsFixed(1)}/s',
                icon: Icons.speed,
                color: Colors.orange,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                label: 'Read Time',
                value: _formatDuration(state.readTime),
                icon: Icons.timer,
                color: Colors.purple,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════
  // Bouton Start / Stop
  // ════════════════════════════════════════
  Widget _buildStartStopButton(InventoryState state) {
    final isRunning = state.isRunning;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: isRunning ? Colors.red : Colors.blue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(
          isRunning ? Icons.stop : Icons.play_arrow,
          color: Colors.white,
          size: 28,
        ),
        label: Text(
          isRunning ? 'Arrêter l\'inventaire' : 'Démarrer l\'inventaire',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: () {
          if (isRunning) {
            ref.read(inventoryProvider.notifier).stopInventory();
          } else {
            ref.read(inventoryProvider.notifier).startInventory();
          }
        },
      ),
    );
  }

  // ════════════════════════════════════════
  // Bannière erreur
  // ════════════════════════════════════════
  Widget _buildErrorBanner(String error) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: Colors.red[100],
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  // Helpers
  // ════════════════════════════════════════
  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}