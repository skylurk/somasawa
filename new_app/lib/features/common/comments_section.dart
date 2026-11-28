import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/form_widgets.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// Comment thread with @tagging, shown under the daily agenda and the weekly
/// objectives. Figma: "Daily Agenda / comment ..." and
/// "Curriculum / Objectives / Week 1 (Tag someone)".
class CommentsSection extends ConsumerStatefulWidget {
  const CommentsSection({
    super.key,
    required this.target,
    required this.classId,
    required this.targetId,
    required this.pageOwnerId,
    required this.pageLabel,
    required this.link,
  });

  final CommentTarget target;
  final String classId;
  final String targetId;

  /// The teacher whose page this is; they are notified of others' comments.
  final String pageOwnerId;

  /// Used in notifications: "your Daily Agenda on JUL 11".
  final String pageLabel;
  final String link;

  @override
  ConsumerState<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends ConsumerState<CommentsSection> {
  final _text = TextEditingController();
  final _tagged = <Educator>[];
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _tag() async {
    final colleagues = ref.read(colleaguesProvider).value ?? const <Educator>[];
    if (colleagues.isEmpty) return;
    final picked = await showMenuSheet<Educator>(
      context,
      title: 'Tag someone',
      items: [
        for (final e in colleagues)
          (
            label: '${e.fullName} (${e.role.label})',
            value: e,
            destructive: false,
          ),
      ],
    );
    if (picked == null) return;
    setState(() {
      if (!_tagged.any((e) => e.id == picked.id)) _tagged.add(picked);
      final t = _text.text;
      _text.text =
          '${t.isEmpty || t.endsWith(' ') ? t : '$t '}@${picked.fullName} ';
    });
  }

  Future<void> _send(Educator me) async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    await ref
        .read(teachingRepositoryProvider)
        .addComment(
          target: widget.target,
          classId: widget.classId,
          targetId: widget.targetId,
          author: me,
          text: text,
          // Only people whose @name is still in the text count as tagged.
          taggedEducatorIds: [
            for (final e in _tagged)
              if (text.contains('@${e.fullName}')) e.id,
          ],
          pageOwnerId: widget.pageOwnerId,
          pageLabel: widget.pageLabel,
          link: widget.link,
          now: ref.read(clockProvider)(),
        );
    if (mounted) {
      setState(() {
        _text.clear();
        _tagged.clear();
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentEducatorProvider);
    if (me == null) return const SizedBox.shrink();
    ref.watch(colleaguesProvider); // warm the tag list
    final comments =
        ref
            .watch(
              commentsProvider((
                classId: widget.classId,
                targetId: widget.targetId,
              )),
            )
            .value ??
        const <Comment>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const SizedBox(height: 16),
        Text(
          'COMMENT',
          style: AppText.xSmall(AppText.medium)
              .copyWith(color: AppColors.neutral500),
        ),
        for (final c in comments)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Symbols.forum_rounded,
                      size: 18,
                      fill: 1,
                      color: AppColors.primary500,
                    ),
                    const SizedBox(width: 8),
                    Text(c.authorName, style: AppText.body(AppText.medium)),
                    if (c.authorId == me.id)
                      Text(
                        '  (ME)',
                        style: AppText.xSmall().copyWith(
                          color: AppColors.neutral500,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      DateFormat('MMM d').format(c.createdAt).toUpperCase(),
                      style: AppText.xSmall().copyWith(
                        color: AppColors.neutral500,
                      ),
                    ),
                    if (c.authorId == me.id)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete comment',
                        onPressed: () => ref
                            .read(teachingRepositoryProvider)
                            .deleteComment(c.id),
                        icon: const Icon(Symbols.delete_rounded, size: 18),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 26, top: 2),
                  child: Text(c.text, style: AppText.small()),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: Key('comment-input-${widget.target.name}'),
                controller: _text,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                style: AppText.body(),
                decoration: const InputDecoration(
                  hintText: 'Write a comment...',
                  fillColor: AppColors.neutral200,
                  border: OutlineInputBorder(borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              key: Key('comment-tag-${widget.target.name}'),
              tooltip: 'Tag someone',
              onPressed: _tag,
              icon: const Icon(Symbols.alternate_email_rounded),
            ),
            IconButton(
              key: Key('comment-send-${widget.target.name}'),
              tooltip: 'Send',
              onPressed: _text.text.trim().isEmpty ? null : () => _send(me),
              icon: const Icon(Symbols.send_rounded, fill: 1),
              color: AppColors.primary500,
            ),
          ],
        ),
      ],
    );
  }
}
