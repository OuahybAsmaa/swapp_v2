import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibration/vibration.dart';
import '../../providers/scanner_provider.dart';

class ScannerPage extends ConsumerWidget {
  const ScannerPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scannerState = ref.watch(scannerProvider);

    // Écouter les nouveaux scans pour vibrer et afficher alerte
    ref.listen<ScannerState>(scannerProvider, (previous, next) {
      if (previous?.scans.length != next.scans.length && next.scans.isNotEmpty) {
        // Nouveau scan détecté
        Vibration.vibrate(duration: 200);

        final lastScan = next.scans.last;
        _showScanAlert(context, lastScan.data);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner RFID Zebra'),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: () {
              ref.read(scannerProvider.notifier).clearScans();
            },
            tooltip: 'Effacer tous les scans',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildScannerStatus(context, scannerState),
          _buildToggleButton(context, ref, scannerState),
          _buildScanCount(scannerState),
          Expanded(
            child: _buildScansList(context, scannerState),
          ),
        ],
      ),
    );
  }
  Widget _buildScannerStatus(BuildContext context, ScannerState state) {
    if (!state.isInitialized) {
      return Container(
        padding: const EdgeInsets.all(20),
        color: Colors.orange[100],
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 15),
            Text('Initialisation du scanner...', style: TextStyle(fontSize: 16)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      color: state.isScannerEnabled ? Colors.green[100] : Colors.red[100],
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            state.isScannerEnabled ? Icons.wifi_tethering : Icons.wifi_tethering_off,
            color: state.isScannerEnabled ? Colors.green : Colors.red,
            size: 30,
          ),
          const SizedBox(width: 15),
          Text(
            state.isScannerEnabled ? '📡 Scanner ACTIVÉ' : '🔴 Scanner DÉSACTIVÉ',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(BuildContext context, WidgetRef ref, ScannerState state) {
    if (!state.isInitialized) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () {
            ref.read(scannerProvider.notifier).toggleScanner();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: state.isScannerEnabled ? Colors.red : Colors.green,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(
            state.isScannerEnabled ? 'DÉSACTIVER LE SCANNER' : 'ACTIVER LE SCANNER',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildScanCount(ScannerState state) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      color: Colors.grey[200],
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Tags scannés :', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(20)),
            child: Text('${state.scans.length}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildScansList(BuildContext context, ScannerState state) {
    if (state.scans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.qr_code_scanner, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 20),
            Text(
              state.isScannerEnabled ? 'En attente de scan...' : 'Activez le scanner pour commencer',
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: state.scans.length,
      reverse: true,
      itemBuilder: (context, index) {
        final scan = state.scans[state.scans.length - 1 - index];
        final time = '${scan.timestamp.hour}:${scan.timestamp.minute.toString().padLeft(2, '0')}:${scan.timestamp.second.toString().padLeft(2, '0')}';

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 5),
          elevation: 3,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.blue,
              child: Text('${state.scans.length - index}', style: const TextStyle(color: Colors.white)),
            ),
            title: Text(scan.data, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: Text('Scanné à $time${scan.labelType != null ? ' • ${scan.labelType}' : ''}'),
            trailing: const Icon(Icons.chevron_right),
          ),
        );
      },
    );
  }

  void _showScanAlert(BuildContext context, String data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 10),
            Text('Tag scanné !'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Données :', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(5)),
              child: Text(data, style: const TextStyle(fontSize: 16)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}