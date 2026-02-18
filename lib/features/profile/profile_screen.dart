import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  String _bible = 'KJV';
  double _fontScale = 1.0;

  final _bibleOptions = const ['KJV', 'NKJV', 'ESV', 'NIV', 'NLT'];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        if (!mounted) return;
        _toast('Not signed in');
        return;
      }

      final row = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      if (row != null) {
        _name.text = (row['display_name'] ?? '') as String;
        _bible = (row['preferred_bible_version'] ?? 'KJV') as String;

        final fs = row['editor_font_scale'];
        if (fs is num) _fontScale = fs.toDouble();
      }
    } catch (e) {
      if (!mounted) return;
      _toast('Failed to load profile: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        if (!mounted) return;
        _toast('Not signed in');
        return;
      }

      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id,
        'display_name': _name.text.trim(),
        'preferred_bible_version': _bible,
        'editor_font_scale': _fontScale,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      _toast('Saved');
    } catch (e) {
      if (!mounted) return;
      _toast('Failed to save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF111111) : const Color(0xFFF4F4F4);
    final card = isDark ? const Color(0xFF1A1A1A) : Colors.white;
    final fill = isDark ? const Color(0xFF232323) : const Color(0xFFF2F2F2);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(
            onPressed: (_loading || _saving) ? null : _saveProfile,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Material(
                    color: card,
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ListView(
                        children: [
                          const Text(
                            'Profile',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _name,
                            decoration: InputDecoration(
                              hintText: 'Display name',
                              filled: true,
                              fillColor: fill,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 16,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Preferences',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Bible version
                          Container(
                            decoration: BoxDecoration(
                              color: fill,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _bibleOptions.contains(_bible)
                                    ? _bible
                                    : 'KJV',
                                isExpanded: true,
                                items: _bibleOptions
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text('Bible version: $v'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(() => _bible = v);
                                },
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Editor font scale
                          Container(
                            decoration: BoxDecoration(
                              color: fill,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Editor text size: ${_fontScale.toStringAsFixed(2)}×',
                                  style: TextStyle(
                                    color:
                                        isDark ? Colors.white70 : Colors.black87,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Slider(
                                  value: _fontScale.clamp(0.85, 1.35),
                                  min: 0.85,
                                  max: 1.35,
                                  divisions: 10,
                                  onChanged: (v) =>
                                      setState(() => _fontScale = v),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),
                          const Divider(),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 52,
                            child: OutlinedButton(
                              onPressed: _signOut,
                              child: const Text('Sign out'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
