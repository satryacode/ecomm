import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// The two places the sidebar can take the cashier.
enum AppSection { katalog, riwayat }

/// The narrowest window the three columns are laid out for.
const double minimumShellWidth = 1024;

const double _sidebarWidth = 200;
const double _panelWidth = 320;

/// The frame around the working screen: the sidebar on the left, [content] in
/// the middle and [panel] on the right.
///
/// A window narrower than [minimumShellWidth] gets a message instead, and
/// neither [content] nor [panel] is built. Their widget state is therefore
/// lost, so anything that must survive a resize has to be held above the shell.
///
/// The [Scaffold] sits under the content column only. A SnackBar therefore
/// appears there, whoever shows it, and never covers the foot of the panel.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.section,
    required this.onSection,
    required this.cashierName,
    required this.onLogout,
    required this.content,
    required this.panel,
  });

  /// The section highlighted in the sidebar.
  final AppSection section;
  final ValueChanged<AppSection> onSection;
  final String cashierName;
  final VoidCallback onLogout;
  final Widget content;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < minimumShellWidth) {
          // Still a Scaffold: a SnackBar needs one to be shown on.
          return const Scaffold(body: _TooNarrow());
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: const ValueKey('shell-sidebar'),
              width: _sidebarWidth,
              child: _Sidebar(
                section: section,
                onSection: onSection,
                cashierName: cashierName,
                onLogout: onLogout,
              ),
            ),
            // There is no AppBar, so each column keeps clear of the status
            // bar and the screen edges by itself.
            Expanded(
              child: Scaffold(
                body: SafeArea(left: false, right: false, child: content),
              ),
            ),
            SizedBox(
              key: const ValueKey('shell-panel'),
              width: _panelWidth,
              child: Material(
                color: AppColors.card,
                child: SafeArea(left: false, child: panel),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.section,
    required this.onSection,
    required this.cashierName,
    required this.onLogout,
  });

  final AppSection section;
  final ValueChanged<AppSection> onSection;
  final String cashierName;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppColors.sidebar,
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                child: Text(
                  'Kasir Kantin',
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.card,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _SidebarButton(
                icon: Icons.restaurant_menu,
                label: 'Katalog',
                selected: section == AppSection.katalog,
                onPressed: () => onSection(AppSection.katalog),
              ),
              const SizedBox(height: 4),
              _SidebarButton(
                icon: Icons.history,
                label: 'Riwayat',
                selected: section == AppSection.riwayat,
                onPressed: () => onSection(AppSection.riwayat),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text(
                  cashierName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.page),
                ),
              ),
              _SidebarButton(
                icon: Icons.logout,
                label: 'Keluar',
                selected: false,
                onPressed: onLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the sidebar. The selected one is filled with the accent.
class _SidebarButton extends StatelessWidget {
  const _SidebarButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      // The theme draws text buttons in the dark text colour, made for white
      // surfaces. On the sidebar both colours have to be set here.
      style: TextButton.styleFrom(
        foregroundColor: selected ? AppColors.onAccent : AppColors.card,
        backgroundColor: selected ? AppColors.accent : null,
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(48),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

/// Shown in place of the three columns when they cannot fit.
class _TooNarrow extends StatelessWidget {
  const _TooNarrow();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Layar terlalu sempit. Perbesar jendela atau putar perangkat ke '
          'posisi landscape.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
