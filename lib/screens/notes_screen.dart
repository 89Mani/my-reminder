import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';

String _noteTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return formatDateTime(d, h24: store.use24h);
}

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  String _query = '';

  void _open(Note n) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditor(note: n)));
  }

  Future<void> _confirmDelete(Note n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this note?'),
        content: Text(n.title.trim().isEmpty ? 'This note will be removed.' : '"${n.title}" will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await store.deleteNote(n.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notepad', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final all = store.sortedNotes();
          final q = _query.trim().toLowerCase();
          final list = q.isEmpty
              ? all
              : all
                  .where((n) => n.title.toLowerCase().contains(q) || n.body.toLowerCase().contains(q))
                  .toList();

          if (all.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sticky_note_2_outlined, size: 56, color: scheme.primary),
                    const SizedBox(height: 12),
                    Text('No notes yet', style: text.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Write down work details, ideas or anything you want to keep.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search notes',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('No notes match "$_query"', textAlign: TextAlign.center),
                ),
              for (final n in list)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  color: scheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: scheme.outlineVariant.withAlpha(140)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(n),
                    onLongPress: () => _confirmDelete(n),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            n.title.trim().isEmpty ? n.body.trim().split('\n').first : n.title.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          if (n.title.trim().isNotEmpty && n.body.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                n.body.trim(),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(_noteTime(n.updated),
                              style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_notes',
        onPressed: () => _open(Note(id: store.newId())),
        icon: const Icon(Icons.edit),
        label: const Text('New note'),
      ),
    );
  }
}

class NoteEditor extends StatefulWidget {
  final Note note;
  const NoteEditor({super.key, required this.note});

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  Timer? _debounce;
  bool _dirty = false;
  bool _deleted = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.note.title);
    _body = TextEditingController(text: widget.note.body);
  }

  Note _current() => Note(id: widget.note.id, title: _title.text, body: _body.text);

  void _changed(String _) {
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _flush);
  }

  void _flush() {
    if (!_dirty || _deleted) return;
    _dirty = false;
    store.saveNote(_current());
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this note?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      _deleted = true;
      _debounce?.cancel();
      final nav = Navigator.of(context);
      await store.deleteNote(widget.note.id);
      nav.pop();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_dirty && !_deleted) {
      final n = _current();
      Future.microtask(() => store.saveNote(n));
    }
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Note'),
        actions: [
          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
          IconButton(
            tooltip: 'Save',
            icon: const Icon(Icons.check),
            onPressed: () {
              _debounce?.cancel();
              _flush();
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Column(
          children: [
            TextField(
              controller: _title,
              onChanged: _changed,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                hintText: 'Title',
                border: InputBorder.none,
              ),
            ),
            Divider(color: scheme.outlineVariant),
            Expanded(
              child: TextField(
                controller: _body,
                onChanged: _changed,
                autofocus: widget.note.isEmpty,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
                decoration: const InputDecoration(
                  hintText: 'Write your notes here…',
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
