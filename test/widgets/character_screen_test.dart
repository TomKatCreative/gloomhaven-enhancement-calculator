import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gloomhaven_enhancement_calc/data/player_classes/character_constants.dart';
import 'package:gloomhaven_enhancement_calc/data/player_classes/player_class_constants.dart';
import 'package:gloomhaven_enhancement_calc/l10n/app_localizations.dart';
import 'package:gloomhaven_enhancement_calc/models/character.dart';
import 'package:gloomhaven_enhancement_calc/models/player_class.dart';
import 'package:gloomhaven_enhancement_calc/shared_prefs.dart';
import 'package:gloomhaven_enhancement_calc/theme/theme_extensions.dart';
import 'package:gloomhaven_enhancement_calc/ui/screens/character_screen.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/section_card.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/resource_card.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/resource_stepper_sheet.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/characters_model.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/town_model.dart';

import '../helpers/fake_database_helper.dart';
import '../helpers/test_helpers.dart';
import '../helpers/test_data.dart';

void main() {
  late FakeDatabaseHelper fakeDb;
  late MockThemeProvider mockTheme;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'showRetiredCharacters': true,
      'darkTheme': false,
      'initialPage': 0,
      'primaryClassColor': 0xff4e7ec1,
      'gameEdition': 0,
      'generalExpanded': true,
      'questAndNotesExpanded': true,
    });
    await SharedPrefs().init();

    fakeDb = FakeDatabaseHelper();
    mockTheme = MockThemeProvider();
  });

  tearDown(() {
    fakeDb.reset();
    mockTheme.reset();
  });

  /// ThemeData with required extensions for CharacterScreen.
  ThemeData testThemeData() {
    return ThemeData(
      dividerTheme: const DividerThemeData(color: Colors.grey),
      extensions: const [
        AppThemeExtension(
          characterPrimary: Color(0xff4e7ec1),
          contrastedPrimary: Color(0xff4e7ec1),
        ),
      ],
    );
  }

  /// Sets up a CharactersModel with the given character and loads it.
  Future<CharactersModel> setupModel({
    required Character character,
    bool isEditMode = false,
  }) async {
    fakeDb.characters = [character];
    final model = CharactersModel(
      databaseHelper: fakeDb,
      themeProvider: mockTheme,
      showRetired: true,
    );
    await model.loadCharacters();
    model.isEditMode = isEditMode;
    return model;
  }

  /// Builds the CharacterScreen wrapped with providers, localization, and
  /// correct theme data. Uses a wider viewport to avoid overflow issues.
  Widget buildTestWidget({
    required CharactersModel model,
    required Character character,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<MockThemeProvider>.value(value: mockTheme),
        ChangeNotifierProvider<CharactersModel>.value(value: model),
        ChangeNotifierProvider<TownModel>(
          create: (_) => TownModel(databaseHelper: fakeDb),
        ),
      ],
      child: MaterialApp(
        theme: testThemeData(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: CharacterScreen(character: character)),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────
  // Group 1: Character Header (pinned)
  // ────────────────────────────────────────────────────────────────────────

  group('Character Header', () {
    testWidgets('view mode shows character name as AutoSizeText', (
      tester,
    ) async {
      final character = TestData.createCharacter(name: 'Grok the Mighty');
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(AutoSizeText, 'Grok the Mighty'),
        findsWidgets,
      );
      // No TextFormField for name in view mode
      expect(find.byKey(ValueKey('name_${character.uuid}')), findsNothing);
    });

    testWidgets('edit mode shows name TextFormField with initial value', (
      tester,
    ) async {
      final character = TestData.createCharacter(name: 'Editable Name');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final nameField = find.byKey(ValueKey('name_${character.uuid}'));
      expect(nameField, findsOneWidget);

      final textFormField = tester.widget<TextFormField>(nameField);
      expect(textFormField.initialValue, 'Editable Name');
    });

    testWidgets('name field not editable for retired character', (
      tester,
    ) async {
      final character = TestData.createRetiredCharacter(name: 'Old Warrior');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Should show AutoSizeText, not TextFormField
      expect(find.widgetWithText(AutoSizeText, 'Old Warrior'), findsWidgets);
      expect(find.byKey(ValueKey('name_${character.uuid}')), findsNothing);
    });

    testWidgets('level badge shows correct level for xp=0 (level 1)', (
      tester,
    ) async {
      final character = TestData.createCharacter(xp: 0);
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('1'), findsWidgets);
    });

    testWidgets('level badge shows correct level for xp=95 (level 3)', (
      tester,
    ) async {
      final character = TestData.createCharacter(xp: 95);
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsWidgets);
    });

    testWidgets('class subtitle displays correctly', (tester) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AutoSizeText, 'Inox Brute'), findsOneWidget);
    });

    testWidgets('traits shown in view mode for Frosthaven class', (
      tester,
    ) async {
      final character = TestData.createCharacter(playerClass: TestData.drifter);
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Outcast'), findsOneWidget);
      expect(find.textContaining('Resourceful'), findsOneWidget);
      expect(find.textContaining('Strong'), findsOneWidget);
    });

    testWidgets('traits hidden in edit mode', (tester) async {
      final character = TestData.createCharacter(playerClass: TestData.drifter);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Outcast · Resourceful · Strong'),
        findsNothing,
      );
    });

    testWidgets('retired label shown for retired character', (tester) async {
      final character = TestData.createRetiredCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('(retired)'), findsWidgets);
    });

    testWidgets('retired label hidden for active character', (tester) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('(retired)'), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 2: _StatsSection (inside General card)
  // ────────────────────────────────────────────────────────────────────────

  group('_StatsSection', () {
    testWidgets('view mode shows XP and Gold as Tooltips', (tester) async {
      final character = TestData.createCharacter(xp: 50, gold: 30);
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final xpTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'XP',
      );
      expect(xpTooltip, findsOneWidget);

      final goldTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Gold',
      );
      expect(goldTooltip, findsOneWidget);

      expect(find.text('50'), findsWidgets);
      expect(find.text('30'), findsWidgets);
    });

    testWidgets('view mode shows battle goal progress tooltip', (tester) async {
      final character = TestData.createCharacter(checkMarks: 5);
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final battleGoalsTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Battle goals',
      );
      expect(battleGoalsTooltip, findsOneWidget);

      expect(find.text('2/3'), findsOneWidget);
    });

    testWidgets('view mode shows hand size when class has handSize', (
      tester,
    ) async {
      // Default test character uses Brute (handSize: 10)
      final character = TestData.createCharacter(xp: 0);
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final handSizeTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Hand size: 10',
      );
      expect(handSizeTooltip, findsOneWidget);
    });

    testWidgets('view mode shows variant hand size for GH2E', (tester) async {
      // Quartermaster: base handSize 9, GH2E handSize 11
      final qm = PlayerClasses.playerClassByClassCode(ClassCodes.quartermaster);
      final character = TestData.createCharacter(
        playerClass: qm,
        variant: Variant.gloomhaven2E,
      );
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final handSizeTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Hand size: 11',
      );
      expect(handSizeTooltip, findsOneWidget);
    });

    testWidgets('edit mode hides hand size tooltip', (tester) async {
      // In edit mode the stats row shows only XP and Gold inputs, so the
      // hand-size widget (with its tooltip) should not be present.
      final character = TestData.createCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final handSizeTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && (w.message?.startsWith('Hand size') ?? false),
      );
      expect(handSizeTooltip, findsNothing);
    });

    testWidgets('retired character shows hand size (no edit mode)', (
      tester,
    ) async {
      // Retired characters always use the view layout regardless of
      // isEditMode, so hand size remains visible.
      final character = TestData.createCharacter(isRetired: true);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final handSizeTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Hand size: 10',
      );
      expect(handSizeTooltip, findsOneWidget);
    });

    testWidgets('view mode shows pocket items tooltip', (tester) async {
      final character = TestData.createCharacter(xp: 0);
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final pocketTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == '1 pocket item allowed',
      );
      expect(pocketTooltip, findsOneWidget);
    });

    testWidgets('edit mode shows XP TextField with correct initial value', (
      tester,
    ) async {
      final character = TestData.createCharacter(xp: 100, notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Find TextFields with numeric keyboard (XP and Gold)
      final numericFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .where((tf) => tf.keyboardType == TextInputType.number)
          .toList();
      expect(numericFields.length, 2);

      // XP field is first
      expect(numericFields[0].controller?.text, '100');
    });

    testWidgets('edit mode shows Gold TextField with correct initial value', (
      tester,
    ) async {
      final character = TestData.createCharacter(gold: 75, notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final numericFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .where((tf) => tf.keyboardType == TextInputType.number)
          .toList();

      expect(numericFields[1].controller?.text, '75');
    });

    testWidgets('XP TextField shows empty string when value is 0', (
      tester,
    ) async {
      final character = TestData.createCharacter(xp: 0, notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final numericFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .where((tf) => tf.keyboardType == TextInputType.number)
          .toList();
      expect(numericFields[0].controller?.text, '');
    });

    testWidgets('Gold TextField shows empty string when value is 0', (
      tester,
    ) async {
      final character = TestData.createCharacter(gold: 0, notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final numericFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .where((tf) => tf.keyboardType == TextInputType.number)
          .toList();
      expect(numericFields[1].controller?.text, '');
    });

    testWidgets('XP suffix shows next level threshold', (tester) async {
      final character = TestData.createCharacter(xp: 0);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('45'), findsOneWidget);
    });

    testWidgets('edit mode shows exposure (add/subtract) buttons', (
      tester,
    ) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Two exposure buttons (one for XP, one for Gold)
      expect(find.byIcon(Icons.exposure), findsNWidgets(2));
    });

    testWidgets('stats fields show view mode for retired character', (
      tester,
    ) async {
      final character = TestData.createRetiredCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final xpTooltip = find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'XP',
      );
      expect(xpTooltip, findsOneWidget);

      // No TextFields
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('XP keystrokes update the in-memory character immediately and '
        'persist after a 300 ms debounce', (tester) async {
      // Regression test for the per-keystroke SQLite write that was
      // replaced with a debounced persist (see commit 16cacb2).
      final character = TestData.createCharacter(xp: 0, notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final xpField = tester
          .widgetList<TextField>(find.byType(TextField))
          .firstWhere((tf) => tf.keyboardType == TextInputType.number);

      final priorUpdates = fakeDb.updateCalls.length;

      // Simulate three quick keystrokes within the debounce window.
      xpField.onChanged?.call('1');
      xpField.onChanged?.call('12');
      xpField.onChanged?.call('123');
      await tester.pump(const Duration(milliseconds: 100));

      // In-memory value is updated immediately on each keystroke so the
      // UI never shows stale data.
      expect(character.xp, 123);

      // No persist has fired yet — the timer is still pending.
      expect(fakeDb.updateCalls.length, priorUpdates);

      // Let the debounce window elapse.
      await tester.pump(const Duration(milliseconds: 350));

      expect(fakeDb.updateCalls.length, priorUpdates + 1);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 3: _CheckmarksAndRetirementsRow (inside General card in edit mode)
  // ────────────────────────────────────────────────────────────────────────

  group('_CheckmarksAndRetirementsRow', () {
    testWidgets('section visible in edit mode for active character', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        previousRetirements: 2,
        checkMarks: 5,
      );
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Scroll down to find the checkmarks section inside the General card
      await tester.ensureVisible(find.text('Previous retirements'));
      await tester.pumpAndSettle();

      expect(find.text('Previous retirements'), findsOneWidget);
      // Battle Goals appears in both the chip nav bar label and in the
      // checkmarks row — look for it inside the General card content
      expect(find.text('Battle goals'), findsWidgets);
    });

    testWidgets('section hidden in view mode', (tester) async {
      final character = TestData.createCharacter(
        previousRetirements: 2,
        checkMarks: 5,
      );
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('Previous retirements'), findsNothing);
    });

    testWidgets('section hidden for retired character even in edit mode', (
      tester,
    ) async {
      final character = TestData.createRetiredCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(find.text('Previous retirements'), findsNothing);
    });

    testWidgets('previous retirements displays correct count', (tester) async {
      final character = TestData.createCharacter(previousRetirements: 3);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Previous retirements'));
      await tester.pumpAndSettle();

      expect(find.text('Previous retirements'), findsOneWidget);
      expect(find.text('3'), findsWidgets);
    });

    testWidgets('checkmarks displays count with /18 suffix', (tester) async {
      final character = TestData.createCharacter(checkMarks: 7);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('/18'));
      await tester.pumpAndSettle();

      expect(find.text('/18'), findsOneWidget);
      expect(find.text('7'), findsWidgets);
    });

    testWidgets('checkmark progress shows correct format', (tester) async {
      // 7 checkmarks: 7 % 3 = 1, so progress = 1
      final character = TestData.createCharacter(checkMarks: 7);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('/3)'));
      await tester.pumpAndSettle();

      expect(find.text('/3)'), findsOneWidget);
    });

    testWidgets('increment retirement button updates character', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        uuid: 'ret-test',
        previousRetirements: 1,
      );
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final addButtons = find.byIcon(Icons.add_circle_outline);
      expect(addButtons, findsNWidgets(2));

      await tester.ensureVisible(addButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(addButtons.first);
      await tester.pumpAndSettle();

      expect(character.previousRetirements, 2);
      expect(fakeDb.updateCalls, contains('ret-test'));
    });

    testWidgets('decrement retirement disabled at 0', (tester) async {
      final character = TestData.createCharacter(previousRetirements: 0);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final subtractButtons = find.byIcon(Icons.remove_circle_outline);
      expect(subtractButtons, findsNWidgets(2));

      await tester.ensureVisible(subtractButtons.first);
      await tester.pumpAndSettle();

      final retirementSubtractButton = tester.widget<IconButton>(
        find
            .ancestor(
              of: subtractButtons.first,
              matching: find.byType(IconButton),
            )
            .first,
      );
      expect(retirementSubtractButton.onPressed, isNull);
    });

    testWidgets('increment checkmark calls increaseCheckmark', (tester) async {
      final character = TestData.createCharacter(
        uuid: 'chk-test',
        checkMarks: 5,
      );
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final addButtons = find.byIcon(Icons.add_circle_outline);
      await tester.ensureVisible(addButtons.last);
      await tester.pumpAndSettle();
      await tester.tap(addButtons.last);
      await Future.microtask(() {});
      await tester.pumpAndSettle();

      expect(character.checkMarks, 6);
      expect(fakeDb.updateCalls, contains('chk-test'));
    });

    testWidgets('decrement checkmark calls decreaseCheckmark', (tester) async {
      final character = TestData.createCharacter(
        uuid: 'chk-dec-test',
        checkMarks: 5,
      );
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final subtractButtons = find.byIcon(Icons.remove_circle_outline);
      await tester.ensureVisible(subtractButtons.last);
      await tester.pumpAndSettle();
      await tester.tap(subtractButtons.last);
      await Future.microtask(() {});
      await tester.pumpAndSettle();

      expect(character.checkMarks, 4);
      expect(fakeDb.updateCalls, contains('chk-dec-test'));
    });

    testWidgets('checkmark add disabled at 18', (tester) async {
      final character = TestData.createCharacter(checkMarks: 18);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final addButtons = find.byIcon(Icons.add_circle_outline);
      await tester.ensureVisible(addButtons.last);
      await tester.pumpAndSettle();

      final checkmarkAddButton = tester.widget<IconButton>(
        find
            .ancestor(of: addButtons.last, matching: find.byType(IconButton))
            .first,
      );
      expect(checkmarkAddButton.onPressed, isNull);
    });

    testWidgets('checkmark subtract disabled at 0', (tester) async {
      final character = TestData.createCharacter(checkMarks: 0);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final subtractButtons = find.byIcon(Icons.remove_circle_outline);
      await tester.ensureVisible(subtractButtons.last);
      await tester.pumpAndSettle();

      final checkmarkSubtractButton = tester.widget<IconButton>(
        find
            .ancestor(
              of: subtractButtons.last,
              matching: find.byType(IconButton),
            )
            .first,
      );
      expect(checkmarkSubtractButton.onPressed, isNull);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 4: _ResourcesContent (inside General card)
  // ────────────────────────────────────────────────────────────────────────

  group('_ResourcesContent', () {
    testWidgets('shows 9 ResourceCard widgets in General card', (tester) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Resources are always visible in the General card (scroll to them)
      await tester.ensureVisible(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      expect(find.byType(ResourceCard), findsNWidgets(9));
    });

    testWidgets('resource cards not tappable in view mode', (tester) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      // Tap a resource card — should not open a stepper sheet
      await tester.tap(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      expect(find.byType(ResourceStepperSheet), findsNothing);
    });

    testWidgets('resource cards not tappable for retired character', (
      tester,
    ) async {
      final character = TestData.createRetiredCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      // Tap a resource card — should not open a stepper sheet
      await tester.tap(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      expect(find.byType(ResourceStepperSheet), findsNothing);
    });

    testWidgets('resource increment calls updateCharacter', (tester) async {
      final character = TestData.createCharacter(uuid: 'res-test');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      // Tap the resource card to open the stepper sheet
      await tester.tap(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      // Tap the add button in the stepper sheet
      final addIcon = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Icons.add_rounded),
      );
      expect(addIcon, findsOneWidget);
      await tester.tap(addIcon);
      await tester.pumpAndSettle();

      expect(fakeDb.updateCalls, contains('res-test'));
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 5: _NotesSection (inside Notes card)
  // ────────────────────────────────────────────────────────────────────────

  group('_NotesSection', () {
    testWidgets('notes card hidden when notes empty and not in edit mode', (
      tester,
    ) async {
      final character = TestData.createCharacter(notes: '');
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // The notes icon should not appear when notes are empty and not editing
      expect(find.byIcon(Icons.book_rounded), findsNothing);
    });

    /// Scrolls the CustomScrollView down enough to bring below-fold
    /// slivers (like Notes) into the viewport so they get built.
    Future<void> scrollToNotes(WidgetTester tester) async {
      final scrollable = find.byType(CustomScrollView);
      await tester.drag(scrollable, const Offset(0, -600));
      await tester.pumpAndSettle();
    }

    testWidgets('notes visible in view mode when notes non-empty', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        notes: 'Remember to buy boots',
      );
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      expect(find.text('Remember to buy boots'), findsOneWidget);
    });

    testWidgets('notes card shown in view mode when notes non-empty', (
      tester,
    ) async {
      final character = TestData.createCharacter(notes: 'Some notes here');
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      // Notes card title (and chip label when PQ disabled) both say "Notes"
      expect(find.text('Notes'), findsWidgets);
      expect(find.byIcon(Icons.book_rounded), findsOneWidget);
    });

    testWidgets('edit mode shows TextFormField even with empty notes', (
      tester,
    ) async {
      final character = TestData.createCharacter(notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      final notesField = find.byKey(ValueKey('notes_${character.uuid}'));
      expect(notesField, findsOneWidget);
    });

    testWidgets('TextFormField has correct initial value', (tester) async {
      final character = TestData.createCharacter(notes: 'My important notes');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      final notesField = find.byKey(ValueKey('notes_${character.uuid}'));
      final field = tester.widget<TextFormField>(notesField);
      expect(field.initialValue, 'My important notes');
    });

    testWidgets('editing notes calls updateCharacter', (tester) async {
      final character = TestData.createCharacter(uuid: 'notes-test', notes: '');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      final notesField = find.byKey(ValueKey('notes_${character.uuid}'));
      await tester.enterText(notesField, 'New note');
      await tester.pumpAndSettle();

      expect(character.notes, 'New note');
      expect(fakeDb.updateCalls, contains('notes-test'));
    });

    testWidgets('notes not editable for retired character', (tester) async {
      final character = TestData.createRetiredCharacter();
      character.notes = 'Old notes';
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await scrollToNotes(tester);

      expect(find.text('Old notes'), findsOneWidget);
      expect(find.byKey(ValueKey('notes_${character.uuid}')), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 6: Section Navigation Chip Bar
  // ────────────────────────────────────────────────────────────────────────

  group('Section Navigation', () {
    testWidgets('chip bar shows all section labels', (tester) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(kTownSheetEnabled ? 'General & party' : 'Stats & resources'),
        findsWidgets,
      );
      expect(find.text('Quest & notes'), findsWidgets);
      // Default test character has no masteries
      expect(find.text('Perks'), findsWidgets);
    });

    /// Finds the chip bar [Container] — the one rendered by
    /// `_SectionNavBarDelegate.build()` with a [BoxDecoration].
    /// It is the ancestor of a [ChoiceChip] that has a `BoxDecoration`.
    Finder findChipBarContainer() {
      return find.ancestor(
        of: find.byType(ChoiceChip).first,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.decoration is BoxDecoration,
        ),
      );
    }

    testWidgets('chip bar is opaque in edit mode (non-retired)', (
      tester,
    ) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final chipBar = findChipBarContainer();
      expect(chipBar, findsOneWidget);

      final container = tester.widget<Container>(chipBar);
      final decoration = container.decoration! as BoxDecoration;
      // In edit mode, the bar should be opaque (surface color, not transparent)
      // even before any scrolling occurs
      expect(decoration.color, isNot(Colors.transparent));
    });

    testWidgets('chip bar is transparent in view mode (initial state)', (
      tester,
    ) async {
      final character = TestData.createCharacter();
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final chipBar = findChipBarContainer();
      expect(chipBar, findsOneWidget);

      final container = tester.widget<Container>(chipBar);
      final decoration = container.decoration! as BoxDecoration;
      // In view mode before scrolling, the bar should be transparent
      expect(decoration.color, Colors.transparent);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 7: UI updates after mutation (Provider rebuild regression tests)
  // ────────────────────────────────────────────────────────────────────────

  group('UI updates after mutation', () {
    testWidgets('incrementing previous retirements updates displayed text', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        uuid: 'ret-ui',
        previousRetirements: 1,
      );
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Scroll to the checkmarks section
      final addButtons = find.byIcon(Icons.add_circle_outline);
      await tester.ensureVisible(addButtons.first);
      await tester.pumpAndSettle();

      await tester.tap(addButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('2'), findsWidgets);
    });

    testWidgets('incrementing checkmarks updates displayed text', (
      tester,
    ) async {
      final character = TestData.createCharacter(uuid: 'chk-ui', checkMarks: 5);
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      final addButtons = find.byIcon(Icons.add_circle_outline);
      await tester.ensureVisible(addButtons.last);
      await tester.pumpAndSettle();

      await tester.tap(addButtons.last);
      await Future.microtask(() {});
      await tester.pumpAndSettle();

      expect(find.text('6'), findsWidgets);
    });

    testWidgets('resource increment updates displayed count', (tester) async {
      SharedPreferences.setMockInitialValues({
        'showRetiredCharacters': true,
        'darkTheme': false,
        'initialPage': 0,
        'primaryClassColor': 0xff4e7ec1,
        'gameEdition': 0,
        'generalExpanded': true,
        'questAndNotesExpanded': true,
      });
      await SharedPrefs().init();

      final character = TestData.createCharacter(uuid: 'res-ui');
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(ResourceCard).first);
      await tester.pumpAndSettle();

      final firstCard = find.byType(ResourceCard).first;
      final initialCountText = find.descendant(
        of: firstCard,
        matching: find.text('0'),
      );
      expect(initialCountText, findsOneWidget);

      // Tap the resource card to open the stepper sheet
      await tester.tap(firstCard);
      await tester.pumpAndSettle();

      // Tap the add button in the stepper sheet
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(Icons.add_rounded),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss the sheet
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      final updatedCountText = find.descendant(
        of: find.byType(ResourceCard).first,
        matching: find.text('1'),
      );
      expect(updatedCountText, findsOneWidget);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 8: General section collapse
  // ────────────────────────────────────────────────────────────────────────

  group('General section collapse', () {
    testWidgets('generalExpanded: false hides General card content', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'showRetiredCharacters': true,
        'darkTheme': false,
        'initialPage': 0,
        'primaryClassColor': 0xff4e7ec1,
        'gameEdition': 0,
        'generalExpanded': false,
        'questAndNotesExpanded': true,
      });
      await SharedPrefs().init();

      final character = TestData.createCharacter();
      final model = await setupModel(character: character);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // General card should exist
      expect(
        find.byWidgetPredicate(
          (w) => w is CollapsibleSectionCard && w.icon == Icons.badge_rounded,
        ),
        findsOneWidget,
      );
      // But ResourceCards should not be visible (collapsed)
      expect(find.byType(ResourceCard), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Group 9: Integration
  // ────────────────────────────────────────────────────────────────────────

  group('Integration', () {
    testWidgets('active character in view mode renders all expected sections', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        name: 'Full Test',
        xp: 50,
        gold: 30,
        notes: 'Test notes',
      );
      final model = await setupModel(character: character, isEditMode: false);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Name
      expect(find.widgetWithText(AutoSizeText, 'Full Test'), findsWidgets);
      // Class subtitle
      expect(find.widgetWithText(AutoSizeText, 'Inox Brute'), findsOneWidget);
      // Stats (view mode tooltips)
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == 'XP'),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Gold'),
        findsOneWidget,
      );
      // General card present
      expect(
        find.byWidgetPredicate(
          (w) => w is CollapsibleSectionCard && w.icon == Icons.badge_rounded,
        ),
        findsOneWidget,
      );
      // Checkmarks should NOT be visible in view mode
      expect(find.text('Previous retirements'), findsNothing);
    });

    testWidgets('retired character disables all editing', (tester) async {
      final character = TestData.createRetiredCharacter(name: 'Done Hero');
      character.notes = 'Legacy notes';
      final model = await setupModel(character: character, isEditMode: true);

      await tester.pumpWidget(
        buildTestWidget(model: model, character: character),
      );
      await tester.pumpAndSettle();

      // Name is not editable (AutoSizeText, not TextFormField)
      expect(find.widgetWithText(AutoSizeText, 'Done Hero'), findsWidgets);
      expect(find.byKey(ValueKey('name_${character.uuid}')), findsNothing);

      // Stats show view mode (Tooltips present, no TextFields)
      expect(find.byType(TextField), findsNothing);

      // Checkmarks section is hidden
      expect(find.text('Previous retirements'), findsNothing);

      // Retired label is shown
      expect(find.text('(retired)'), findsWidgets);
    });
  });

  // ────────────────────────────────────────────────────────────────────────
  // Section chips across swiped pages
  // ────────────────────────────────────────────────────────────────────────

  group('Section chips after swiping', () {
    late Character first;
    late Character second;
    late CharactersModel model;

    Future<void> pumpTwoPages(WidgetTester tester) async {
      first = TestData.createCharacter(uuid: 'a', name: 'First');
      second = TestData.createCharacter(uuid: 'b', name: 'Second');
      fakeDb.characters = [first, second];
      model = CharactersModel(
        databaseHelper: fakeDb,
        themeProvider: mockTheme,
        showRetired: true,
      );
      await model.loadCharacters();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MockThemeProvider>.value(value: mockTheme),
            ChangeNotifierProvider<CharactersModel>.value(value: model),
            ChangeNotifierProvider<TownModel>(
              create: (_) => TownModel(databaseHelper: fakeDb),
            ),
          ],
          child: MaterialApp(
            theme: testThemeData(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PageView(
                controller: model.pageController,
                onPageChanged: model.onPageChanged,
                children: [
                  CharacterScreen(character: first),
                  CharacterScreen(character: second),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> swipe(WidgetTester tester, double dx) async {
      await tester.fling(find.byType(PageView), Offset(dx, 0), 1000);
      await tester.pumpAndSettle();
    }

    Future<void> tapPerksChip(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ChoiceChip, 'Perks').hitTestable());
      await tester.pumpAndSettle();
    }

    testWidgets('chip scrolls the current page once two pages are alive', (
      tester,
    ) async {
      await pumpTwoPages(tester);

      // Swiping keeps the first page alive alongside the second.
      await swipe(tester, -400);
      expect(model.currentCharacter, same(second));

      await tapPerksChip(tester);

      expect(tester.takeException(), isNull);
      expect(model.charScrollOffsetNotifier.value, greaterThan(0));
    });

    testWidgets('app bar offset follows the current page across swipes', (
      tester,
    ) async {
      await pumpTwoPages(tester);

      await tapPerksChip(tester);
      final firstOffset = model.charScrollOffsetNotifier.value;
      expect(firstOffset, greaterThan(0));

      await swipe(tester, -400);
      expect(model.currentCharacter, same(second));
      expect(model.charScrollOffsetNotifier.value, 0);

      // Scrolling the kept-alive first page while it isn't current must not
      // reach the app bar.
      final firstPageScrollable = tester
          .stateList<ScrollableState>(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) => w is CharacterScreen && w.character == first,
                skipOffstage: false,
              ),
              matching: find.byType(Scrollable, skipOffstage: false),
              skipOffstage: false,
            ),
          )
          .firstWhere((s) => s.axisDirection == AxisDirection.down);
      final offstageOffset = firstOffset / 2;
      firstPageScrollable.position.jumpTo(offstageOffset);
      await tester.pump();
      expect(model.charScrollOffsetNotifier.value, 0);

      // Coming back, the first page republishes its current offset.
      await swipe(tester, 400);
      expect(model.currentCharacter, same(first));
      expect(model.charScrollOffsetNotifier.value, offstageOffset);
    });
  });
}
