import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/l10n/app_localizations.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/ghc_app_bar.dart';

class ChangelogScreen extends StatefulWidget {
  const ChangelogScreen({super.key});

  @override
  State<ChangelogScreen> createState() => _ChangelogScreenState();
}

class _ChangelogScreenState extends State<ChangelogScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: Platform.isAndroid,
      child: Scaffold(
        appBar: GHCAppBar(
          title: AppLocalizations.of(context).changelog,
          scrollController: _scrollController,
        ),
        body: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(largePadding),
          children: [
            const _VersionSection(
              version: '4.7.0',
              date: '2026-12-11',
              changes: [
                'Restoring a backup is now safer: the file is fully checked first, and if anything goes wrong your existing data is left unchanged.',
                'If the app can\'t open its database, it now shows a recovery screen with options to export your data and contact the developer.',
                'Swiping between characters is smoother.',
                'Fixed perk and mastery issues for characters created in older versions.',
                'Various behind-the-scenes fixes and improvements.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.6.1',
              date: '2026-07-12',
              changes: [
                'Fixed a crash that could show a blank screen on launch after updating.',
                'Various behind-the-scenes fixes and improvements.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.6.0',
              date: '2026-06-24',
              changes: [
                'Added Jaws of the Lion as a character creation game mode. JotL characters start at level 1, skip personal quests, prosperity, and resources, and have no retirements.',
                'Added a per-character toggle to show or hide the Resources section (on by default for Frosthaven). Hiding it never clears your saved resource counts.',
                'The selected personal quest now stays pinned above the quest list so it is always visible.',
                'Various UI polishes and behind-the-scenes fixes and improvements.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.5.3',
              date: '2026-02-24',
              changes: [
                'Added hand size icon in Stats section.',
                'Gloomhaven 2nd Edition FAQ errata fix for personal quest 12.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.5.2',
              date: '2026-02-23',
              changes: [
                'Added Gloomhaven 2nd Edition, Crimson Scales, and Trail of Ashes personal quests.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.5.1',
              date: '2026-02-16',
              changes: ['Added Frosthaven personal quests.'],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.5.0',
              date: '2026-02-13',
              changes: [
                'Added Gloomhaven personal quests. Gloomhaven 2nd Edition, Frosthaven, and Crimson Scales coming soon.',
                'More UI refinements and improvements.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.4.0',
              date: '2026-02-06',
              changes: [
                'UI overhaul of Enhancement Calculator and Character screens.',
                'Added cost breakdown dialog to Enhancement cost chip.',
                'Added all data (theme, unlocked characters, enhancement calculator) to backup.',
                'Backup now generates a .json file (to better reflect the actual JSON content).',
                'Replaced variant selector dialog with inline popup menu.',
                'Improved app performance.',
                'Various UI polishes and behind-the-scenes fixes and improvements.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.3.2',
              date: '2026-01-18',
              changes: ['Added Alchemancer class.'],
            ),
            SizedBox(height: extraLargePadding),
            _VersionSection(
              version: '4.3.1',
              date: '2026-01-17',
              changes: [
                'Added Gloomhaven 2nd Edition mode to the Enhancement Calculator.',
                'Moved "Scenario 114 Reward" and "Building 44" toggles to Enhancement Calculator page.',
                'Added device information to email feedback pre-populated body text.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            _VersionSection(
              version: '4.3.0',
              date: '2026-01-11',
              changes: [
                'Added all Gloomhaven 2nd Edition unlockable classes.',
                'Added Mercenary Pack classes.',
                '⚠️ Some icons still unavailable for some GH2E and Mercenary Pack classes. Will update when they become available.',
                'Added "Hail\'s Discount" option to Enhancement Calculator.',
                if (Platform.isAndroid)
                  '(US based Android users only) Added "Buy me a Coffee" link to the Settings screen for donations (no added perks or features - just a way to show support)',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.2.2',
              date: '2025-10-16',
              changes: [
                'Added all Gloomhaven 2nd Edition starter classes (locked classes coming soon).',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.2.1',
              date: '2025-10-06',
              changes: [
                'Added Vimthreader, DOME, CORE, and Skitterclaw custom classes from CCUG.',
              ],
            ),
            SizedBox(height: extraLargePadding),
            const _VersionSection(
              version: '4.2.0',
              date: '2025-06-19',
              changes: [
                'Added all Frosthaven variants of Gloomhaven and JotL classes (Crimson Scales coming soon).',
                'Corrected an error present in the "Astral" class perk list.',
                '⚠️ Breaking database migration: backups created before version 4.2.0 can no longer be restored.',
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VersionSection extends StatelessWidget {
  final String version;
  final String date;
  final List<String> changes;

  const _VersionSection({
    required this.version,
    required this.date,
    required this.changes,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              'v$version',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: smallPadding),
            Text(
              date,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: smallPadding),
        ...changes.map(
          (change) => Padding(
            padding: const EdgeInsets.only(
              left: smallPadding,
              bottom: tinyPadding,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• '),
                Expanded(child: Text(change)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
