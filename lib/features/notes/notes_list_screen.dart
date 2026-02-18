import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../data/app_database.dart';
import '../profile/profile_screen.dart';
import 'editor_screen.dart';
import 'note_card.dart';

class NotesListScreen extends StatefulWidget {
  const NotesListScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends State<NotesListScreen> {
  bool _fabVisible = true;

  void _setFabVisible(bool value) {
    if (_fabVisible == value) return;
    setState(() => _fabVisible = value);
  }

  Future<void> _createNote() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditorScreen(
          db: widget.db,
          noteId: null,
          initialTitle: '',
          initialBody: '',
        ),
      ),
    );
  }

  Future<bool> _confirmDelete() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Delete note?'),
              content: const Text("This can't be undone."),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Delete'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<void> _deleteNote(Note note) async {
    await widget.db.deleteNoteById(note.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Note deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await widget.db.createNote(
              title: note.title,
              body: note.body,
              updatedAt: DateTime.fromMillisecondsSinceEpoch(note.updatedAt),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hintColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      appBar: AppBar(
        title: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            "Notes",
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: NotificationListener<UserScrollNotification>(
        onNotification: (notification) {
          final dir = notification.direction;
          if (dir == ScrollDirection.reverse) {
            _setFabVisible(false);
          } else if (dir == ScrollDirection.forward) {
            _setFabVisible(true);
          }
          return false;
        },
        child: StreamBuilder<List<Note>>(
          stream: widget.db.watchAllNotes(),
          builder: (context, snapshot) {
            final notes = snapshot.data ?? const <Note>[];

            if (notes.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 10),
                children: [
                  const SizedBox(height: 40),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      "No Notes",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      "Tap the button to create your first note.",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 600),
                ],
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                top: 10,
                left: 20,
                right: 20,
                bottom: 20,
              ),
              itemCount: notes.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final n = notes[index];
                final isPinned = n.pinned == 1;

                return Slidable(
                  key: ValueKey(n.id),

                  // Swipe RIGHT → Pin/Unpin
                  startActionPane: ActionPane(
                    motion: const DrawerMotion(),
                    extentRatio: 0.28,
                    children: [
                      SlidableAction(
                        onPressed: (_) async {
                          await widget.db.setPinned(n.id, !isPinned);
                        },
                        backgroundColor: isPinned
                            ? Colors.grey.shade700
                            : Colors.amber.shade700,
                        foregroundColor: Colors.white,
                        icon: isPinned
                            ? Icons.push_pin_outlined
                            : Icons.push_pin_rounded,
                        label: isPinned ? 'Unpin' : 'Pin',
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ],
                  ),

                  // Swipe LEFT → Delete (confirm)
                  endActionPane: ActionPane(
                    motion: const DrawerMotion(),
                    extentRatio: 0.28,
                    children: [
                      SlidableAction(
                        onPressed: (_) async {
                          final ok = await _confirmDelete();
                          if (!ok) return;
                          await _deleteNote(n);
                        },
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ],
                  ),

                  child: NoteCard(
                    note: n,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EditorScreen(
                            db: widget.db,
                            noteId: n.id,
                            initialTitle: n.title,
                            initialBody: n.body,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: AnimatedSlide(
        duration: const Duration(milliseconds: 180),
        offset: _fabVisible ? Offset.zero : const Offset(0, 0.25),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: _fabVisible ? 1 : 0,
          child: Padding(
            padding: const EdgeInsets.only(right: 8, bottom: 8),
            child: FloatingActionButton(
              elevation: 2,
              backgroundColor: isDark ? Colors.white : Colors.black,
              onPressed: _createNote,
              child: Icon(
                Icons.edit_rounded,
                color: isDark ? Colors.black : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
