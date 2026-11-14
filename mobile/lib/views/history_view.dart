import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/daily_summary.dart';
import '../models/transaction.dart';
import '../services/api_service.dart';
import '../viewmodels/history_view_model.dart';
import 'widgets/transaction_detail_sheet.dart';

/// What the cashier reads at closing time: one date, its income and its sales.
class HistoryView extends StatefulWidget {
  const HistoryView({super.key});

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => HistoryViewModel(context.read<ApiService>())..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Riwayat')),
        // Consumer, because context.watch cannot see the provider created
        // in this same build.
        body: Consumer<HistoryViewModel>(
          builder: (context, history, _) => Column(
            children: [
              _buildDateRow(history),
              Expanded(child: _buildContent(history)),
            ],
          ),
        ),
      ),
    );
  }

  // The arrows stay enabled in every state, so the cashier can always move
  // off a failed or empty date.
  Widget _buildDateRow(HistoryViewModel history) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Hari sebelumnya',
            onPressed: history.previousDay,
          ),
          Expanded(
            child: Text(
              history.dateLabel,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Hari berikutnya',
            onPressed: history.nextDay,
          ),
        ],
      ),
    );
  }

  Widget _buildContent(HistoryViewModel history) {
    final summary = history.summary;

    if (history.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(history.errorMessage!),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: history.load,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    // Nothing to show yet. Once a day has loaded, its figures stay on screen
    // while the next one is fetched.
    if (summary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        _buildSummaryCard(summary),
        if (history.isLoading) const LinearProgressIndicator(),
        Expanded(child: _buildList(summary)),
      ],
    );
  }

  Widget _buildSummaryCard(DailySummary summary) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  const Text('Total Pemasukan'),
                  Text(formatRupiah(summary.totalIncome),
                      style: textTheme.headlineMedium),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  const Text('Jumlah Transaksi'),
                  Text('${summary.transactionCount} transaksi',
                      style: textTheme.headlineMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(DailySummary summary) {
    if (summary.transactions.isEmpty) {
      return const Center(
        child: Text('Belum ada transaksi berhasil pada tanggal ini.'),
      );
    }

    // Rendered in the order the server sent: newest first.
    return ListView.builder(
      itemCount: summary.transactions.length,
      itemBuilder: (context, index) {
        final tx = summary.transactions[index];
        return ListTile(
          title: Text(_rowTitle(tx)),
          trailing: Text(formatRupiah(tx.total)),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => TransactionDetailSheet(transaction: tx),
          ),
        );
      },
    );
  }

  String _rowTitle(Transaction tx) {
    // paidAt! is safe only because the history endpoint returns paid
    // transactions exclusively, and a paid transaction always has a paid_at.
    return '#${tx.id.toString().padLeft(4, '0')}  '
        '${formatTime(tx.paidAt!.toLocal())}';
  }
}
