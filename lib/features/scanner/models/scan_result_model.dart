class ScanResultModel {
  final String data;
  final DateTime timestamp;
  final String? labelType;

  ScanResultModel({
    required this.data,
    required this.timestamp,
    this.labelType,
  });

  factory ScanResultModel.fromRaw(String rawData, {String? type}) {
    return ScanResultModel(
      data: rawData,
      timestamp: DateTime.now(),
      labelType: type,
    );
  }
}