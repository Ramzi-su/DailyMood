import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:untitled/database.dart';
import 'package:untitled/main.dart';

void main() {
  late Directory dir;

  setUp(() async {
    databaseFactory = databaseFactoryFfiNoIsolate;
    dir = await Directory.systemTemp.createTemp('dailymood_test');
    await databaseFactory.setDatabasesPath(dir.path);
  });

  tearDown(() async {
    await closeAppDatabase();
    await dir.delete(recursive: true);
  });

  // Laisse s'exécuter les accès réels à SQLite, puis les animations.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> openApp(WidgetTester tester) async {
    // Ouverte hors de l'horloge simulée, sinon sa fermeture resterait bloquée.
    await tester.runAsync(openAppDatabase);
    await tester.pumpWidget(DailyMoodApp());
    await tap(tester, find.text('Commencer'));
  }

  Future<void> addNote(WidgetTester tester, String type, String text) async {
    await tap(tester, find.byTooltip('Ajouter une idée ou une remarque'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(type),
      ),
    );
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tap(tester, find.text('Enregistrer'));
  }

  testWidgets('enregistre une humeur', (tester) async {
    await openApp(tester);
    expect(find.text('Aucune humeur enregistrée.'), findsOneWidget);

    await tap(tester, find.byTooltip('Ajouter une humeur'));
    await tap(tester, find.text('😍'));
    await tester.enterText(find.byType(TextField), 'Belle journée');
    await tap(tester, find.text('Enregistrer'));

    expect(find.text('😍'), findsOneWidget);
    expect(find.text('Belle journée'), findsOneWidget);

    // Le conseil affiché ne doit pas recouvrir le bouton d'ajout.
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);
  });

  testWidgets('ajoute, filtre, modifie, supprime et restaure', (tester) async {
    await openApp(tester);
    await tap(tester, find.text('Idées'));
    expect(find.text('Aucune idée ni remarque pour le moment.'), findsOneWidget);

    await addNote(tester, 'Idée', 'Écrire un livre');
    await addNote(tester, 'Remarque', 'Je dors mieux');
    expect(find.text('Écrire un livre'), findsOneWidget);
    expect(find.text('Je dors mieux'), findsOneWidget);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Remarques'));
    expect(find.text('Écrire un livre'), findsNothing);
    expect(find.text('Je dors mieux'), findsOneWidget);

    await tap(tester, find.text('Je dors mieux'));
    await tester.enterText(find.byType(TextField), 'Je dors très bien');
    await tester.pump();
    await tap(tester, find.text('Enregistrer'));
    expect(find.text('Je dors mieux'), findsNothing);
    expect(find.text('Je dors très bien'), findsOneWidget);

    await tap(tester, find.byTooltip('Supprimer'));
    expect(find.text('Je dors très bien'), findsNothing);
    await tap(tester, find.text('Annuler'));
    expect(find.text('Je dors très bien'), findsOneWidget);
  });

  testWidgets('refuse une note vide', (tester) async {
    await openApp(tester);
    await tap(tester, find.text('Idées'));
    await tap(tester, find.byTooltip('Ajouter une idée ou une remarque'));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  test('la migration v1 -> v2 conserve les humeurs', () async {
    final old = await openDatabase(
      p.join(dir.path, 'mood.db'),
      version: 1,
      onCreate:
          (db, _) => db.execute(
            'CREATE TABLE moods(id INTEGER PRIMARY KEY, date TEXT, mood TEXT, note TEXT)',
          ),
    );
    await old.insert('moods', {'date': '2025-01-01', 'mood': '😄', 'note': 'x'});
    await old.close();

    final db = await openAppDatabase();
    expect(await db.query('moods'), hasLength(1));
    expect(await db.query('ideas'), isEmpty);
  });
}
