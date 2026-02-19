import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  Timer? _debounce;
  int? _noteId;

  bool _saving = false;

  double _fontScale = 1.0;
  bool _prefsLoaded = false;

  @override
  void initState() {
    super.initState();
    _noteId = widget.noteId;

    _title = TextEditingController(text: widget.initialTitle);
    _body = TextEditingController(text: widget.initialBody);

    _title.addListener(_onChanged);
    _body.addListener(_onChanged);

    _loadEditorPrefs();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _title.removeListener(_onChanged);
    _body.removeListener(_onChanged);
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _loadEditorPrefs() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        if (mounted) setState(() => _prefsLoaded = true);
        return;
      }

      final row = await Supabase.instance.client
          .from('profiles')
          .select('editor_font_scale')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      final fs = row?['editor_font_scale'];
      if (fs is num) _fontScale = fs.toDouble();
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => _prefsLoaded = true);
    }
  }

  void _onChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 650), () {
      _autosave();
    });
  }

  bool _hasContent(String title, String body) =>
      title.trim().isNotEmpty || body.trim().isNotEmpty;

  String _deriveTitle(String title, String body) {
    final t = title.trim();
    if (t.isNotEmpty) return t;

    final b = body.trim();
    if (b.isEmpty) return 'Untitled';

    final firstLine = b.split('\n').first.trim();
    if (firstLine.isEmpty) return 'Untitled';

    const maxLen = 60;
    return firstLine.length <= maxLen
        ? firstLine
        : '${firstLine.substring(0, maxLen)}…';
  }

  Future<void> _performSave() async {
    if (_saving) return;

    final rawTitle = _title.text;
    final rawBody = _body.text;

    if (!_hasContent(rawTitle, rawBody)) return;

    if (mounted) setState(() => _saving = true);

    try {
      final now = DateTime.now();
      final title = _deriveTitle(rawTitle, rawBody);
      final body = rawBody;

      if (_noteId == null) {
        final uid = Supabase.instance.client.auth.currentUser?.id;

        final id = await widget.db.createNote(
          title: title,
          body: body,
          now: now,
          userId: uid,
        );

        _noteId = id;
      } else {
        await widget.db.updateNote(
          id: _noteId!,
          title: title,
          body: body,
          now: now,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _autosave() async {
    await _performSave();
  }

  Future<void> _saveAndExit() async {
    _debounce?.cancel();
    await _performSave();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _share() async {
    final title = _deriveTitle(_title.text, _body.text);
    final body = _body.text.trim();
    final text = body.isEmpty ? title : '$title\n\n$body';

    await SharePlus.instance.share(
      ShareParams(text: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF111111) : const Color(0xFFF4F4F4);
    final card = isDark ? const Color(0xFF1A1A1A) : Colors.white;
    final subtle = isDark ? Colors.white54 : Colors.black45;

    final scale = _fontScale.clamp(0.85, 1.35);
    final titleSize = 26.0 * scale;
    final bodySize = 16.0 * scale;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: _saving ? null : _saveAndExit,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share_outlined),
            onPressed: _share,
          ),
          TextButton(
            onPressed: _saving ? null : _saveAndExit,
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
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: (_title.text.trim().isEmpty) ? 0.7 : 1.0,
                  child: TextField(
                    controller: _title,
                    style: TextStyle(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.1,
                    ),
                    decoration: InputDecoration(
                      hintText: "Title",
                      hintStyle: TextStyle(color: subtle),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Divider(
                  height: 16,
                  color: isDark ? Colors.white10 : Colors.black12,
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: TextField(
                    controller: _body,
                    maxLines: null,
                    expands: true,
                    keyboardType: TextInputType.multiline,
                    textAlignVertical: TextAlignVertical.top,
                    style: TextStyle(
                      fontSize: bodySize,
                      height: 1.45,
                    ),
                    decoration: InputDecoration(
                      hintText: "Type '/' for commands (coming soon)",
                      hintStyle: TextStyle(color: subtle),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      _prefsLoaded ? '' : 'Loading preferences…',
                      style: TextStyle(fontSize: 12, color: subtle),
                    ),
                    const Spacer(),
                    Text(
                      _saving ? 'Saving…' : 'Saved',
                      style: TextStyle(fontSize: 12, color: subtle),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
