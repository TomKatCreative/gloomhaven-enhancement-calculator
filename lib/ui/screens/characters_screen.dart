import 'package:material_ui/material_ui.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/l10n/app_localizations.dart';
import 'package:gloomhaven_enhancement_calc/theme/theme_extensions.dart';
import 'package:gloomhaven_enhancement_calc/ui/screens/create_character_screen.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/character/character_page_theme.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/characters_model.dart';
import 'package:provider/provider.dart';

import 'character_screen.dart';

class CharactersScreen extends StatefulWidget {
  const CharactersScreen({super.key});

  @override
  State<CharactersScreen> createState() => _CharactersScreenState();
}

class _CharactersScreenState extends State<CharactersScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    CharactersModel charactersModel = context.read<CharactersModel>();
    return _buildContent(context, charactersModel);
  }

  Widget _buildContent(BuildContext context, CharactersModel charactersModel) {
    // Only the visible character list matters here. Rebuilding re-runs build
    // on every kept-alive CharacterScreen in the PageView, so swipes, edit
    // mode and edits to a character's data must not trigger it. Character
    // has identity equality, so a reload (e.g. restoring a backup of the same
    // characters) still rebuilds and hands the pages the new objects.
    context.select<CharactersModel, (int, bool)>(
      (m) => (Object.hashAll(m.characters), m.retiredCharactersAreHidden),
    );
    if (charactersModel.characters.isEmpty) {
      final l10n = AppLocalizations.of(context);
      final textTheme = Theme.of(context).textTheme;

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(extraLargePadding),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                l10n.createCharacterPrompt(
                  charactersModel.retiredCharactersAreHidden
                      ? l10n.articleA
                      : l10n.articleYourFirst,
                ),
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: extraLargePadding),
              FilledButton.icon(
                onPressed: () =>
                    CreateCharacterScreen.show(context, charactersModel),
                icon: const Icon(Icons.add),
                label: Text(l10n.createCharacter),
              ),
              if (charactersModel.retiredCharactersAreHidden) ...[
                const SizedBox(height: largePadding),
                TextButton(
                  onPressed: () => charactersModel.toggleShowRetired(),
                  child: Text(
                    l10n.showRetiredCharacters,
                    style: TextStyle(
                      color: Theme.of(context).contrastedPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    } else {
      return PageView.builder(
        controller: charactersModel.pageController,
        onPageChanged: (index) {
          charactersModel.onPageChanged(index);
          ScaffoldMessenger.of(context).removeCurrentSnackBar();
        },
        itemCount: charactersModel.characters.length,
        itemBuilder: (context, int index) {
          final character = charactersModel.characters[index];

          return Container(
            constraints: BoxConstraints(
              maxWidth: ResponsiveLayout.characterMaxWidth(context),
            ),
            child: CharacterPageTheme(
              character: character,
              // Pages aren't keyed by index, so after a delete or a filter
              // change a State would otherwise carry over to another character.
              child: CharacterScreen(
                key: ValueKey(character.uuid),
                character: character,
              ),
            ),
          );
        },
      );
    }
  }

  @override
  bool get wantKeepAlive => true;
}
