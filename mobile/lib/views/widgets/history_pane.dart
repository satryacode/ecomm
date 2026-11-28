import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../format.dart';
import '../../models/daily_summary.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/history_view_model.dart';

/// What the cashier reads at closing time: one date, its income and its sales.
/// The content column of Riwayat.
///
/// It holds no state of its own. The shell stops building it in a window that
/// is too narrow, so the date and the chosen sale are in [HistoryViewModel],
/// which the caller provides.
class HistoryPane extends StatelessWidget {
  const HistoryPane({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryViewModel>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, history),
        Expanded(child: _buildContent(history)),
      ],
    );
  }

  // The arrows stay enabled in every state, so the cashier can always move
  // off a failed or empty date.
  Widget _buildHeader(BuildContext context, HistoryViewModel history) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 0),
      child: Row(
        children: [
          Text('Riwayat', style: textTheme.titleLarge),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Hari sebelumnya',
                  onPressed: history.previousDay,
                ),
                // A long date in a narrow column shrinks rather than being
                // cut off.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      history.dateLabel,
                      style: textTheme.titleMedium,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Hari berikutnya',
                  onPressed: history.nextDay,
                ),
              ],
            ),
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
        _buildSummary(summary),
        if (history.isLoading) const LinearProgressIndicator(),
        Expanded(child: _buildList(history, summary)),
      ],
    );
  }

  Widget _buildSummary(DailySummary summary) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            child: _SummaryBox(
              label: 'Total Pemasukan',
              value: formatRupiah(summary.totalIncome),
            ),
          ),
          Expanded(
            child: _SummaryBox(
              label: 'Jumlah Transaksi',
              value: '${summary.transactionCount} transaksi',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(HistoryViewModel history, DailySummary summary) {
    if (summary.transactions.isEmpty) {
      return const Center(
        child: Text('Belum ada transaksi berhasil pada tanggal ini.'),
      );
    }

    // A row's fill is painted on the nearest Material, not by the row. This
    // one is the size of the list and clips, so the selected row's fill cannot
    // show above or below the list once the row has scrolled out of it.
    return Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.hardEdge,
      // Rendered in the order the server sent: newest first.
      child: ListView.builder(
        itemCount: summary.transactions.length,
        itemBuilder: (context, index) {
          final tx = summary.transactions[index];
          return ListTile(
            title: Text(formatTransactionTitle(tx)),
            trailing: Text(formatRupiah(tx.total)),
            // The money the cashier adds up at closing time, so not the small
            // grey text a ListTile gives its trailing side. The tile sets the
            // colour of this style itself: textColor, or selectedColor.
            leadingAndTrailingTextStyle: Theme.of(context).textTheme.titleMedium
                ?.copyWith(
                  fontWeight: FontWeight.w600,
                  // Equal-width digits, so the amounts line up.
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
            textColor: AppColors.text,
            selected: history.selected?.id == tx.id,
            // Both are set here because a selected row is otherwise written in
            // the theme's primary colour, the pale accent, which cannot be
            // read on white.
            selectedColor: AppColors.onAccent,
            selectedTileColor: AppColors.accent,
            onTap: () => history.select(tx),
          );
        },
      ),
    );
  }
}

/// One of the day's two figures.
class _SummaryBox extends StatelessWidget {
  const _SummaryBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            // A very large figure shrinks rather than breaking in two.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
