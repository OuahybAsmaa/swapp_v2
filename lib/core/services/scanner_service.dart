//c'est le fichier qui communique avec le materiel zebra via flutter-datawedge

import 'package:flutter_datawedge/flutter_datawedge.dart';

class ScannerService {
  final FlutterDataWedge _dataWedge = FlutterDataWedge();

  // Initialiser le scanner
  Future<void> initialize() async {
    await _dataWedge.initialize();
    await _dataWedge.createDefaultProfile(profileName: "SwappProfile");
  }

  // Stream des scans
  Stream<ScanResult> get scanStream => _dataWedge.onScanResult;

  // Activer le scanner
  Future<void> enableScanner() async {
    await _dataWedge.enableScanner(true);
  }

  // Désactiver le scanner
  Future<void> disableScanner() async {
    await _dataWedge.enableScanner(false);
  }

}