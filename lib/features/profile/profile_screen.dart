import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/app_database.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.db,
    this.onForceSync,
  });

  final AppDatabase db;

  // Provided by main.dart (AutoSync.force)
  final Future<void> Function()? onForceSync;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _syncing = false;

  double _fontScale = 1.0;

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
        setState(() => _loading = false);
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
        final fs = row['editor_font_scale'];
        if (fs is num) _fontScale = fs.toDouble();
      }
    } catch (e) {
      if (!mounted) return;
      _toast('Failed to load profile');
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
        'editor_font_scale': _fontScale,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      _toast('Saved');
    } catch (e) {
      if (!mounted) return;
      _toast('Save failed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _forceSyncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);

    try {
      await widget.onForceSync?.call();

      if (!mounted) return;
      _toast('Notes synced');
    } catch (e) {
      if (!mounted) return;
      _toast('Sync failed');
    } finally {
      if (mounted) setState(() => _syncing = false);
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
                            'Account',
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
                            'Appearance',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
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
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black87,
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
                          SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              onPressed:
                                  (_syncing || widget.onForceSync == null)
                                      ? null
                                      : _forceSyncNow,
                              icon: _syncing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.sync),
                              label: Text(
                                  _syncing ? 'Syncing…' : 'Force sync'),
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
