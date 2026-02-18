import 'package:flutter/material.dart';
import '../../data/app_database.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.db,
    required this.noteId,
    required this.initialTitle,
    required this.initialBody,
  });

  final AppDatabase db;
  final int? noteId;
  final String initialTitle;
  final String initialBody;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _body;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initialTitle);
    _body = TextEditingController(text: widget.initialBody);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _saveAndExit() async {
    final title = _title.text;
    final body = _body.text;

    final hasContent =
        title.trim().isNotEmpty || body.trim().isNotEmpty;

    if (!hasContent) {
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }

    final now = DateTime.now();

    if (widget.noteId == null) {
      await widget.db.createNote(
        title: title,
        body: body,
        updatedAt: now,
      );
    } else {
      await widget.db.updateNote(
        id: widget.noteId!,
        title: title,
        body: body,
        updatedAt: now,
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? const Color(0xFF1A1A1A) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: _saveAndExit,
        ),
        actions: [
          TextButton(
            onPressed: _saveAndExit,
            child: const Text(
              "Done",
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: card,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(
                    hintText: "Title",
                    border: InputBorder.none,
                  ),
                ),
                const Divider(height: 16),
                Expanded(
                  child: TextField(
                    controller: _body,
                    maxLines: null,
                    expands: true,
                    keyboardType: TextInputType.multiline,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.35,
                    ),
                    decoration: const InputDecoration(
                      hintText: "Start writing...",
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
