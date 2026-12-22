import 'package:material_ui/material_ui.dart';

import 'journal_components.dart';
import 'updates/settings.dart';

/// A screen shown before the journal opens, under the nib header. Its
/// settings menu keeps updates reachable without an account.
class EntryPage extends StatelessWidget {
  const EntryPage({
    super.key,
    this.title = 'Pawisdom',
    this.updates = true,
    this.footer,
    required this.children,
  });

  /// Waits for something that has no message yet.
  const EntryPage.loading({super.key})
    : title = 'Pawisdom',
      updates = true,
      footer = null,
      children = const [
        SizedBox(height: 96),
        Center(child: CircularProgressIndicator(semanticsLabel: 'Loading')),
      ];

  final String title;

  /// Whether the settings menu shows.
  final bool updates;
  final Widget? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 80,
      title: JournalBrand(title),
      actions: [if (updates) const UpdateSettings()],
    ),
    bottomNavigationBar: footer,
    // These pages are short, so all of it is built for screen readers.
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
