import 'package:flutter/material.dart';

import 'database.dart';

enum IdeaType {
  idea('Idée', 'Idées', Icons.lightbulb_outline),
  remark('Remarque', 'Remarques', Icons.comment_outlined);

  const IdeaType(this.label, this.pluralLabel, this.icon);

  final String label;
  final String pluralLabel;
  final IconData icon;
}

class Idea {
  const Idea({
    this.id,
    required this.date,
    required this.type,
    required this.content,
  });

  factory Idea.fromMap(Map<String, Object?> map) => Idea(
    id: map['id'] as int,
    date: map['date'] as String,
    type: IdeaType.values.byName(map['type'] as String),
    content: map['content'] as String,
  );

  final int? id;
  final String date;
  final IdeaType type;
  final String content;

  Map<String, Object?> toMap() => {
    'id': id,
    'date': date,
    'type': type.name,
    'content': content,
  };
}

class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key});

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  List<Idea>? _ideas;
  IdeaType? _filter;

  @override
  void initState() {
    super.initState();
    _loadIdeas();
  }

  Future<void> _loadIdeas() async {
    final db = await openAppDatabase();
    final rows = await db.query('ideas', orderBy: 'date DESC, id DESC');
    if (!mounted) return;
    setState(() => _ideas = rows.map(Idea.fromMap).toList());
  }

  Future<void> _editIdea([Idea? idea]) async {
    final result = await showDialog<Idea>(
      context: context,
      builder: (_) => _IdeaDialog(idea: idea, initialType: _filter),
    );
    if (result == null) return;

    final db = await openAppDatabase();
    if (idea == null) {
      await db.insert('ideas', result.toMap());
    } else {
      await db.update(
        'ideas',
        result.toMap(),
        where: 'id = ?',
        whereArgs: [idea.id],
      );
    }
    await _loadIdeas();
  }

  Future<void> _deleteIdea(Idea idea) async {
    final messenger = ScaffoldMessenger.of(context);
    final db = await openAppDatabase();
    await db.delete('ideas', where: 'id = ?', whereArgs: [idea.id]);
    await _loadIdeas();

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${idea.type.label} supprimée'),
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () async {
              await db.insert('ideas', idea.toMap());
              await _loadIdeas();
            },
          ),
        ),
      );
  }

  Widget _buildList() {
    final all = _ideas;
    if (all == null) return const Center(child: CircularProgressIndicator());

    final ideas =
        all.where((i) => _filter == null || i.type == _filter).toList();
    if (ideas.isEmpty) {
      return Center(
        child: Text(switch (_filter) {
          null => 'Aucune idée ni remarque pour le moment.',
          IdeaType.idea => 'Aucune idée pour le moment.',
          IdeaType.remark => 'Aucune remarque pour le moment.',
        }),
      );
    }
    return ListView.builder(
      // Laisse la place au bouton flottant sous le dernier élément.
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: ideas.length,
      itemBuilder: (context, index) {
        final idea = ideas[index];
        return Card(
          child: ListTile(
            leading: Icon(idea.type.icon, semanticLabel: idea.type.label),
            title: Text(idea.content),
            subtitle: Text(idea.date),
            onTap: () => _editIdea(idea),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Supprimer',
              onPressed: () => _deleteIdea(idea),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Idées et remarques')),
      body: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final type in [null, ...IdeaType.values])
                  ChoiceChip(
                    label: Text(type?.pluralLabel ?? 'Tout'),
                    selected: _filter == type,
                    onSelected: (_) => setState(() => _filter = type),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildList()),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add-idea',
        tooltip: 'Ajouter une idée ou une remarque',
        onPressed: _editIdea,
        child: const Icon(Icons.edit),
      ),
    );
  }
}

class _IdeaDialog extends StatefulWidget {
  const _IdeaDialog({this.idea, this.initialType});

  final Idea? idea;
  final IdeaType? initialType;

  @override
  State<_IdeaDialog> createState() => _IdeaDialogState();
}

class _IdeaDialogState extends State<_IdeaDialog> {
  late final _controller = TextEditingController(text: widget.idea?.content);
  late IdeaType _type =
      widget.idea?.type ?? widget.initialType ?? IdeaType.idea;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop(
      context,
      Idea(
        id: widget.idea?.id,
        date: widget.idea?.date ?? formatDate(DateTime.now()),
        type: _type,
        content: _controller.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.idea == null ? 'Nouvelle note' : 'Modifier la note'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final type in IdeaType.values)
                ChoiceChip(
                  label: Text(type.label),
                  selected: _type == type,
                  onSelected: (_) => setState(() => _type = type),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Écris ici ton idée ou ta remarque...',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder:
              (context, value, _) => FilledButton(
                onPressed: value.text.trim().isEmpty ? null : _save,
                child: const Text('Enregistrer'),
              ),
        ),
      ],
    );
  }
}
