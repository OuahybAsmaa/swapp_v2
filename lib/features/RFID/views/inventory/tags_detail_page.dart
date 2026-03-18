import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/inventory_provider.dart';
import '../../models/tag_model.dart';

enum MemoryBank { none, epc, tid, user, reserved, tamper }

extension MemoryBankExtension on MemoryBank {
  String get label {
    switch (this) {
      case MemoryBank.none:     return 'None';
      case MemoryBank.epc:      return 'EPC';
      case MemoryBank.tid:      return 'TID';
      case MemoryBank.user:     return 'User';
      case MemoryBank.reserved: return 'Reserved';
      case MemoryBank.tamper:   return 'Tamper';
    }
  }
}

class TagsDetailPage extends ConsumerStatefulWidget {
  const TagsDetailPage({Key? key}) : super(key: key);

  @override
  ConsumerState<TagsDetailPage> createState() => _TagsDetailPageState();
}

class _TagsDetailPageState extends ConsumerState<TagsDetailPage> {
  MemoryBank _selectedBank = MemoryBank.none;

  void _onMemoryBankChanged(MemoryBank bank) {
    setState(() => _selectedBank = bank);
    ref.read(inventoryProvider.notifier)
        .configureMemoryBank(bank.label.toUpperCase());
  }

  @override
  Widget build(BuildContext context) {
    final state       = ref.watch(inventoryProvider);
    final filteredTags = _filterTags(state.tags);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Détail des tags'),
        backgroundColor: Colors.blue,
      ),
      body: Column(
        children: [
          _buildHeader(state, filteredTags),
          Expanded(child: _buildTagsTable(filteredTags)),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  // Header
  // ════════════════════════════════════════
  Widget _buildHeader(InventoryState state, List<TagModel> filteredTags) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.grey[100],
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<MemoryBank>(
                  value: _selectedBank,
                  isExpanded: true,
                  items: MemoryBank.values.map((bank) {
                    return DropdownMenuItem(
                      value: bank,
                      child: Text(bank.label,
                          style: const TextStyle(fontSize: 14)),
                    );
                  }).toList(),
                  onChanged: (bank) {
                    if (bank != null) _onMemoryBankChanged(bank);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          _buildCounter(
            label: 'U',
            value: filteredTags.length,
            color: Colors.blue,
            tooltip: 'Unique tags',
          ),
          const SizedBox(width: 8),
          _buildCounter(
            label: 'T',
            value: filteredTags.fold(0, (sum, t) => sum + t.count),
            color: Colors.green,
            tooltip: 'Total reads',
          ),
        ],
      ),
    );
  }

  Widget _buildCounter({
    required String label,
    required int value,
    required Color color,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$value',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color)),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════
  // Tableau
  // ════════════════════════════════════════
  Widget _buildTagsTable(List<TagModel> tags) {
    if (tags.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('Aucun tag trouvé',
                style: TextStyle(fontSize: 16, color: Colors.grey[500])),
          ],
        ),
      );
    }

    return Column(
      children: [
        _buildTableHeader(),
        Expanded(
          child: ListView.builder(
            itemCount: tags.length,
            itemBuilder: (context, index) =>
                _buildTagRow(tags[index], index),
          ),
        ),
      ],
    );
  }

  Widget _buildTableHeader() {
    final showExtra = _selectedBank != MemoryBank.none;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.blue[700],
      child: Row(
        children: [
          Expanded(
            flex: showExtra ? 3 : 5,
            child: const Text('EPC',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ),
          if (showExtra)
            Expanded(
              flex: 3,
              child: Text(_selectedBank.label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
            ),
          const SizedBox(
            width: 60,
            child: Text('Count',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ),
          const SizedBox(
            width: 70,
            child: Text('RSSI',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildTagRow(TagModel tag, int index) {
    final isEven    = index % 2 == 0;
    final showExtra = _selectedBank != MemoryBank.none;

    Color rssiColor;
    if (tag.rssi >= -60)      rssiColor = Colors.green;
    else if (tag.rssi >= -80) rssiColor = Colors.orange;
    else                      rssiColor = Colors.red;

    String extraData = '';
    switch (_selectedBank) {
      case MemoryBank.tid:
        extraData = tag.tidData.isNotEmpty ? tag.tidData : '—';
        break;
      case MemoryBank.epc:
      case MemoryBank.user:
      case MemoryBank.reserved:
      case MemoryBank.tamper:
        extraData = tag.memoryBankData.isNotEmpty ? tag.memoryBankData : '—';
        break;
      case MemoryBank.none:
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isEven ? Colors.white : Colors.grey[50],
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: showExtra ? 3 : 5,
            child: Text(
              tag.epc,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  letterSpacing: 0.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (showExtra)
            Expanded(
              flex: 3,
              child: Text(
                extraData,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Colors.purple[700]),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          SizedBox(
            width: 60,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${tag.count}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[700]),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(
              tag.rssiDisplay,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: rssiColor),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  // Filtre
  // ════════════════════════════════════════
  List<TagModel> _filterTags(List<TagModel> tags) {
    if (_selectedBank == MemoryBank.none) return tags;
    return tags;
  }
}