/// Character management and CRUD operations.
///
/// [CharactersModel] is the primary model for character data, handling:
/// - Character CRUD operations (create, read, update, delete)
/// - Character list navigation via PageView
/// - Edit mode state
/// - Perk and mastery selection
/// - Theme synchronization with character colors
///
/// ## Provider Dependencies
///
/// This model is handed [ThemeProvider] at creation (a plain
/// `ChangeNotifierProvider` in `main.dart` reads it once) and pushes the
/// selected character's color into it.
/// It also uses [DatabaseHelper] singleton for SQLite persistence.
///
/// ## Character Filtering
///
/// The [characters] getter returns a filtered list based on [showRetired].
/// Internal operations use [_characters] for the full list.
///
/// ## Navigation
///
/// Characters are displayed in a horizontal PageView. The model manages:
/// - [pageController] for page transitions
/// - [currentCharacter] for the selected character
/// - Smart index calculation when toggling retired visibility
///
/// ## Edition-Specific Behavior
///
/// Character creation uses [GameEdition] to determine:
/// - Maximum starting level
/// - Starting gold formula
///
/// See also:
/// - [Character] for the character data model
/// - [ThemeProvider] for theme synchronization
/// - `docs/viewmodels_reference.md` for full documentation
library;

import 'package:material_ui/material_ui.dart';
import 'package:gloomhaven_enhancement_calc/data/database_helper_interface.dart';
import 'package:gloomhaven_enhancement_calc/data/masteries/masteries_repository.dart';
import 'package:gloomhaven_enhancement_calc/data/perks/perks_repository.dart';
import 'package:gloomhaven_enhancement_calc/data/personal_quest_service.dart';
import 'package:gloomhaven_enhancement_calc/data/personal_quests/personal_quests_repository.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/data/player_classes/player_class_constants.dart';
import 'package:gloomhaven_enhancement_calc/models/character.dart';
import 'package:gloomhaven_enhancement_calc/models/game_edition.dart';
import 'package:gloomhaven_enhancement_calc/models/mastery/character_mastery.dart';
import 'package:gloomhaven_enhancement_calc/models/perk/character_perk.dart';
import 'package:gloomhaven_enhancement_calc/models/player_class.dart';
import 'package:gloomhaven_enhancement_calc/shared_prefs.dart';
import 'package:gloomhaven_enhancement_calc/theme/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

/// Manages character data, CRUD operations, and list navigation.
///
/// This is the primary model for character management, coordinating between
/// the UI, database, and theme system.
///
/// Key responsibilities:
/// - Load/save characters to SQLite via [databaseHelper]
/// - Track current character and page position
/// - Handle edit mode and perk/mastery selection
/// - Sync theme colors with current character's class
class CharactersModel with ChangeNotifier {
  CharactersModel({
    required this.databaseHelper,
    required this.themeProvider,
    required this.showRetired,
  }) : _personalQuestService = PersonalQuestService(
         databaseHelper: databaseHelper,
       );

  final PersonalQuestService _personalQuestService;

  List<Character> _characters = [];
  Character? currentCharacter;
  IDatabaseHelper databaseHelper;
  ThemeProvider themeProvider;
  PageController pageController = PageController(
    initialPage: SharedPrefs().currentCharacterIndex,
  );
  bool isScrolledToTop = true;
  ScrollController enhancementCalcScrollController = ScrollController();

  /// Notifier for the current character page's scroll offset.
  /// Updated by the current [CharacterScreen] on both user scrolls and metrics corrections
  /// (e.g. section collapse). Listened to by [GHCAnimatedAppBar] for tint.
  final ValueNotifier<double> charScrollOffsetNotifier = ValueNotifier<double>(
    0,
  );

  bool showRetired;
  bool _isEditMode = false;

  /// Bumped on every notification except a page swipe or an edit-mode
  /// toggle, i.e. whenever character data changes.
  ///
  /// Character pages stay mounted across swipes. A swipe changes nothing they
  /// draw and only the current page shows edit mode, so page widgets watch
  /// this plus their own page's edit mode (see
  /// [CharacterPageWatch.watchCharacterPage]) rather than the whole model,
  /// which rebuilt every visited page on each swipe.
  int get revision => _revision;
  int _revision = 0;

  @override
  void notifyListeners() {
    _revision++;
    super.notifyListeners();
  }

  // ===========================================================================
  // Section expansion state (passthrough to SharedPrefs, no notify needed)
  // ===========================================================================

  bool get generalExpanded => SharedPrefs().generalExpanded;
  set generalExpanded(bool v) => SharedPrefs().generalExpanded = v;

  bool get questAndNotesExpanded => SharedPrefs().questAndNotesExpanded;
  set questAndNotesExpanded(bool v) => SharedPrefs().questAndNotesExpanded = v;

  bool get perksAndMasteriesExpanded => SharedPrefs().perksAndMasteriesExpanded;
  set perksAndMasteriesExpanded(bool v) =>
      SharedPrefs().perksAndMasteriesExpanded = v;

  bool get isEditMode => _isEditMode;

  set isEditMode(bool value) {
    _isEditMode = value;
    // Skips the revision bump: see [revision].
    super.notifyListeners();
  }

  @override
  void dispose() {
    pageController.dispose();
    enhancementCalcScrollController.dispose();
    charScrollOffsetNotifier.dispose();
    super.dispose();
  }

  void toggleShowRetired({Character? character}) {
    if (_characters.isEmpty) {
      _toggleSettingOnly();
      return;
    }

    final int targetIndex = _calculateTargetIndex(character);
    _applyToggleAndNavigate(targetIndex);
  }

  void _toggleSettingOnly() {
    showRetired = !showRetired;
    notifyListeners();
  }

  int _calculateTargetIndex(Character? providedCharacter) {
    // If specific character provided, use it
    if (providedCharacter != null) {
      return _characters.indexOf(providedCharacter);
    }

    // If no current character and retired are hidden, go to first
    if (currentCharacter == null && retiredCharactersAreHidden) {
      return 0;
    }

    // Handle current character scenarios
    if (currentCharacter != null) {
      return _getIndexForCurrentCharacter();
    }

    return 0; // Fallback
  }

  int _getIndexForCurrentCharacter() {
    if (currentCharacter!.isRetired) {
      return _findIndexWhenCurrentIsRetired();
    } else if (showRetired) {
      return _findIndexWhenCurrentIsActive();
    } else {
      return _characters.indexOf(currentCharacter!);
    }
  }

  int _findIndexWhenCurrentIsRetired() {
    // Find next non-retired character after current
    final currentIndex = characters.indexOf(currentCharacter!);

    for (int i = currentIndex + 1; i < characters.length; i++) {
      if (!characters[i].isRetired) {
        // Convert to non-retired list index
        return _getNonRetiredCharacters().indexOf(characters[i]);
      }
    }

    // No non-retired character found after current, go to last non-retired
    final nonRetiredList = _getNonRetiredCharacters();
    return nonRetiredList.isNotEmpty ? nonRetiredList.length - 1 : 0;
  }

  int _findIndexWhenCurrentIsActive() {
    // Current character is active, find its position in non-retired list
    return _getNonRetiredCharacters().indexOf(currentCharacter!);
  }

  List<Character> _getNonRetiredCharacters() {
    return _characters.where((character) => !character.isRetired).toList();
  }

  void _applyToggleAndNavigate(int targetIndex) {
    showRetired = !showRetired;
    SharedPrefs().showRetiredCharacters = showRetired;

    if (targetIndex >= 0) {
      jumpToPage(targetIndex);
      _setCurrentCharacter(index: targetIndex);
    }

    notifyListeners();
  }

  bool get retiredCharactersAreHidden {
    return !showRetired && _characters.isNotEmpty;
  }

  List<Character> get characters => showRetired
      ? _characters
      : _characters.where((character) => !character.isRetired).toList();

  set characters(List<Character> characters) {
    _characters = characters;
    notifyListeners();
  }

  Future<List<Character>> loadCharacters() async {
    List<Character> loadedCharacters = await databaseHelper
        .queryAllCharacters();
    for (Character character in loadedCharacters) {
      character.characterPerks = await _loadPerks(character);
      character.characterMasteries = await _loadMasteries(character);
    }
    _characters = loadedCharacters;

    _setCurrentCharacter(index: SharedPrefs().currentCharacterIndex);
    notifyListeners();
    return characters;
  }

  void onPageChanged(int index) {
    SharedPrefs().currentCharacterIndex = index;
    isScrolledToTop = true;
    charScrollOffsetNotifier.value = 0.0;
    _setCurrentCharacter(index: index);
    _isEditMode = false;
    // Skips the revision bump: see [revision].
    super.notifyListeners();
  }

  Future<void> createCharacter(
    String name,
    PlayerClass selectedClass, {
    int initialLevel = 1,
    int previousRetirements = 0,
    GameEdition edition = GameEdition.gloomhaven,
    int prosperityLevel = 0,
    Variant variant = Variant.base,
    String? personalQuestId,
    String? partyId,
    bool showResources = true,
    bool jawsOfTheLionEdition = false,
  }) async {
    final pqId = personalQuestId ?? '';
    final pqProgress = personalQuestId != null
        ? List.filled(
            PersonalQuestsRepository.getById(
                  personalQuestId,
                )?.requirements.length ??
                0,
            0,
          )
        : <int>[];
    Character character = Character(
      uuid: const Uuid().v1(),
      name: name,
      playerClass: selectedClass,
      previousRetirements: previousRetirements,
      xp: PlayerClasses.xpByLevel(initialLevel),
      gold: edition.startingGold(
        level: initialLevel,
        prosperityLevel: prosperityLevel,
      ),
      variant: variant,
      personalQuestId: pqId,
      personalQuestProgress: pqProgress,
      partyId: partyId,
      showResources: showResources,
      jawsOfTheLionEdition: jawsOfTheLionEdition,
    );
    character.id = await databaseHelper.insertCharacter(character);
    character.characterPerks = await _loadPerks(character);

    character.characterMasteries = await _loadMasteries(character);

    _characters.add(character);
    if (characters.length > 1) {
      _animateToPage(characters.indexOf(character));
    }
    _setCurrentCharacter(index: characters.indexOf(character));
    notifyListeners();
  }

  Future<void> deleteCurrentCharacter() async {
    _isEditMode = false;
    int index = characters.indexOf(currentCharacter!);
    await databaseHelper.deleteCharacter(currentCharacter!);
    _characters.remove(currentCharacter);
    _setCurrentCharacter(index: index);
    notifyListeners();
  }

  void _setCurrentCharacter({required int index}) {
    if (characters.isEmpty) {
      currentCharacter = null;
      SharedPrefs().currentCharacterIndex = 0;
    } else {
      if (index < 0 || index >= characters.length) {
        currentCharacter = characters.last;
        SharedPrefs().currentCharacterIndex = characters.length - 1;
      } else {
        currentCharacter = characters[index];
        SharedPrefs().currentCharacterIndex = index;
      }
    }
    updateThemeForCharacter(themeProvider);
  }

  void updateThemeForCharacter(ThemeProvider themeProvider) {
    if (characters.isEmpty) {
      themeProvider.updateSeedColor(const Color(kDefaultSeedColor));
    } else if (currentCharacter != null) {
      themeProvider.updateSeedColor(
        currentCharacter!.getEffectiveColor(
          themeProvider.useDarkMode ? Brightness.dark : Brightness.light,
        ),
      );
    }
  }

  void _animateToPage(int index) {
    if (pageController.hasClients) {
      pageController.animateToPage(
        index,
        duration: pageAnimationDuration,
        curve: Curves.easeIn,
      );
    }
  }

  void jumpToPage(int index) {
    if (pageController.hasClients) {
      pageController.jumpToPage(index);
      _setCurrentCharacter(index: index);
    }
  }

  Future<void> retireCurrentCharacter() async {
    if (currentCharacter != null) {
      _isEditMode = false;
      int index = characters.indexOf(currentCharacter!);
      currentCharacter!.isRetired = !currentCharacter!.isRetired;
      await databaseHelper.updateCharacter(currentCharacter!);
      _setCurrentCharacter(index: index);
      notifyListeners();
    }
  }

  Future<void> updateCharacter(Character character) async {
    await databaseHelper.updateCharacter(character);
    notifyListeners();
  }

  void increaseCheckmark(Character character) {
    if (character.checkMarks < Character.maxCheckMarks) {
      updateCharacter(character..checkMarks += 1);
    }
  }

  void decreaseCheckmark(Character character) {
    if (character.checkMarks > 0) {
      updateCharacter(character..checkMarks -= 1);
    }
  }

  Future<List<CharacterPerk>> _loadPerks(Character character) async {
    // Load perk definitions from repository (single source of truth)
    character.perks
      ..clear()
      ..addAll(
        PerksRepository.getPerksForCharacter(
          character.playerClass.classCode,
          character.variant,
        ),
      );

    // Return character-specific perk selections from database
    return await databaseHelper.queryCharacterPerks(character.uuid);
  }

  Future<List<CharacterMastery>> _loadMasteries(Character character) async {
    if (!character.shouldShowMasteries) {
      return [];
    }
    // Load mastery definitions from repository (single source of truth)
    character.masteries
      ..clear()
      ..addAll(
        MasteriesRepository.getMasteriesForCharacter(
          character.playerClass.classCode,
          character.variant,
        ),
      );
    return await databaseHelper.queryCharacterMasteries(character.uuid);
  }

  Future<void> togglePerk({
    required List<CharacterPerk> characterPerks,
    required CharacterPerk perk,
    required bool value,
  }) async {
    for (CharacterPerk characterPerk in characterPerks) {
      if (characterPerk.associatedPerkId == perk.associatedPerkId) {
        characterPerk.characterPerkIsSelected = value;
      }
    }
    await databaseHelper.updateCharacterPerk(perk, value);
    notifyListeners();
  }

  Future<void> toggleMastery({
    required List<CharacterMastery> characterMasteries,
    required CharacterMastery mastery,
    required bool value,
  }) async {
    for (CharacterMastery characterMastery in characterMasteries) {
      if (characterMastery.associatedMasteryId == mastery.associatedMasteryId) {
        characterMastery.characterMasteryAchieved = value;
      }
    }
    await databaseHelper.updateCharacterMastery(mastery, value);
    notifyListeners();
  }

  /// Updates the personal quest for a character, resetting progress.
  Future<void> updatePersonalQuest(Character character, String? questId) async {
    await _personalQuestService.updateQuest(character, questId);
    notifyListeners();
  }

  /// Updates progress for a single requirement of the personal quest.
  ///
  /// Returns `true` if this update caused the quest to become fully complete
  /// (i.e., it was not complete before but is now). Returns `false` otherwise.
  Future<bool> updatePersonalQuestProgress(
    Character character,
    int requirementIndex,
    int value,
  ) async {
    final result = await _personalQuestService.updateProgress(
      character,
      requirementIndex,
      value,
    );
    notifyListeners();
    return result;
  }

  /// Whether all personal quest requirements are met for the given character.
  bool isPersonalQuestComplete(Character character) {
    return PersonalQuestService.isComplete(character);
  }

  /// Assigns a character to a party (or null to unassign).
  Future<void> assignCharacterToParty(
    Character character,
    String? partyId,
  ) async {
    character.partyId = partyId;
    await databaseHelper.assignCharacterToParty(character.uuid, partyId);
    notifyListeners();
  }
}

extension CharacterPageWatch on BuildContext {
  /// Use instead of `watch<CharactersModel>()` inside [character]'s page, and
  /// `read<CharactersModel>()` for the model itself.
  ///
  /// Rebuilds on every change to character data and when this page enters or
  /// leaves edit mode, but not on a swipe or another page's edit-mode toggle.
  /// Returns whether this page is in edit mode.
  bool watchCharacterPage(Character character) {
    return select<CharactersModel, (bool, int)>(
      (m) => (
        m.isEditMode && m.currentCharacter?.uuid == character.uuid,
        m.revision,
      ),
    ).$1;
  }
}
