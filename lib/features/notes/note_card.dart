import 'package:flutter/material.dart';
import '../../data/app_database.dart';

class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
  });

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1A1A1A) : Colors.white;
    final subtitleColor = isDark ? Colors.white60 : Colors.black54;

    final title = note.title.trim().isEmpty ? "Untitled" : note.title.trim();
    final preview =
        note.body.trim().isEmpty ? "No additional text" : note.body.trim();

    final isPinned = note.pinned == 1;

    return SizedBox(
      width: double.infinity,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: subtitleColor,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isPinned) ...[
                  const SizedBox(width: 10),
                  Icon(
                    Icons.push_pin_rounded,
                    size: 18,
                    color: subtitleColor,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
