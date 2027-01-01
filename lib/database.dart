import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<Database>? _database;

/// Base locale partagée par les écrans, ouverte une seule fois.
Future<Database> openAppDatabase() => _database ??= _open();

/// Ferme la base ; le prochain [openAppDatabase] la rouvrira.
Future<void> closeAppDatabase() async {
  final database = _database;
  _database = null;
  await (await database)?.close();
}

Future<Database> _open() async {
  return openDatabase(
    p.join(await getDatabasesPath(), 'mood.db'),
    version: 2,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE moods(id INTEGER PRIMARY KEY, date TEXT, mood TEXT, note TEXT)',
      );
      await _createIdeas(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) await _createIdeas(db);
    },
  );
}

Future<void> _createIdeas(Database db) => db.execute(
  'CREATE TABLE ideas(id INTEGER PRIMARY KEY, date TEXT NOT NULL, '
  'type TEXT NOT NULL, content TEXT NOT NULL)',
);

/// Date au format AAAA-MM-JJ, tel que stocké en base.
String formatDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
