import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/l10n/app_localizations.dart';
import 'package:gloomhaven_enhancement_calc/shared_prefs.dart';
import 'package:gloomhaven_enhancement_calc/ui/widgets/ghc_animated_app_bar.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/app_model.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/characters_model.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/enhancement_calculator_model.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/town_model.dart';

import '../helpers/fake_database_helper.dart';
import '../helpers/test_data.dart';
import '../helpers/test_helpers.dart';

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
    });
    await SharedPrefs().init();

    fakeDb = FakeDatabaseHelper();
    mockTheme = MockThemeProvider();
  });

  tearDown(() {
    fakeDb.reset();
    mockTheme.reset();
  });

  CharactersModel createModel({bool showRetired = true}) {
    return CharactersModel(
      databaseHelper: fakeDb,
      themeProvider: mockTheme,
      showRetired: showRetired,
    );
  }

  group('Retire Button Icon', () {
    testWidgets('shows retire icon (work_off) for active character', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.work_off_rounded), findsOneWidget);
      expect(find.byIcon(Icons.work_rounded), findsNothing);
    });

    testWidgets('shows unretire icon (work) for retired character', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: true);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.work_rounded), findsOneWidget);
      expect(find.byIcon(Icons.work_off_rounded), findsNothing);
    });

    testWidgets('retire button not visible when not in edit mode', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = false;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.work_off_rounded), findsNothing);
      expect(find.byIcon(Icons.delete_rounded), findsNothing);
    });

    testWidgets('tapping retire button calls retireCurrentCharacter', (
      tester,
    ) async {
      final character = TestData.createCharacter(
        uuid: 'tap-test',
        isRetired: false,
      );
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_off_rounded));
      await tester.pumpAndSettle();

      expect(model.currentCharacter!.isRetired, isTrue);
      expect(fakeDb.updateCalls, contains('tap-test'));
    });

    testWidgets('icon changes after retiring', (tester) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      // Before retiring: shows work_off
      expect(find.byIcon(Icons.work_off_rounded), findsOneWidget);

      // Tap to retire
      await tester.tap(find.byIcon(Icons.work_off_rounded));
      await tester.pumpAndSettle();

      // After retiring: _handleRetire exits edit mode, so retire/delete
      // buttons are no longer in the app bar.
      // Re-enter edit mode to see the updated icon.
      model.isEditMode = true;
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.work_rounded), findsOneWidget);
      expect(find.byIcon(Icons.work_off_rounded), findsNothing);
    });
  });

  group('Retire Button Tooltip', () {
    testWidgets('shows "Retire" tooltip for active character', (tester) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      final tooltip = find.byWidgetPredicate(
        (widget) => widget is Tooltip && widget.message == 'Retire',
      );
      expect(tooltip, findsOneWidget);
    });

    testWidgets('shows "Unretire" tooltip for retired character', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: true);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      final tooltip = find.byWidgetPredicate(
        (widget) => widget is Tooltip && widget.message == 'Unretire',
      );
      expect(tooltip, findsOneWidget);
    });
  });

  group('Retire Snackbar', () {
    testWidgets('says "retired" after retiring an active character', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_off_rounded));
      await tester.pumpAndSettle();

      expect(find.text('${character.name} retired'), findsOneWidget);
      expect(find.text('${character.name} unretired'), findsNothing);
    });

    testWidgets('says "unretired" after unretiring a retired character', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: true);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_rounded));
      await tester.pumpAndSettle();

      expect(find.text('${character.name} unretired'), findsOneWidget);
      expect(find.text('${character.name} retired'), findsNothing);
    });

    testWidgets('offers a "Show" action only when retired are hidden', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel(showRetired: false);
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_off_rounded));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(SnackBarAction, 'Show'), findsOneWidget);
    });

    testWidgets('has no "Show" action when retired are already shown', (
      tester,
    ) async {
      final character = TestData.createCharacter(isRetired: false);
      fakeDb.characters = [character];
      final model = createModel();
      await model.loadCharacters();
      model.isEditMode = true;

      await tester.pumpWidget(
        _buildTestApp(model: model, themeProvider: mockTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.work_off_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBarAction), findsNothing);
    });
  });
}

/// Builds a minimal test app with GHCAnimatedAppBar in a Scaffold.
/// Sets appModel.page to the characters page so retire/delete actions appear.
Widget _buildTestApp({
  required CharactersModel model,
  required MockThemeProvider themeProvider,
}) {
  final appModel = AppModel();
  appModel.page = kCharactersPageIndex;

  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: themeProvider),
      ChangeNotifierProvider.value(value: model),
      ChangeNotifierProvider.value(value: appModel),
      ChangeNotifierProvider(create: (_) => EnhancementCalculatorModel()),
      ChangeNotifierProvider(
        create: (_) => TownModel(databaseHelper: FakeDatabaseHelper()),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(appBar: GHCAnimatedAppBar()),
    ),
  );
}
