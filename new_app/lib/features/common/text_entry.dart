import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Bottom sheet with one multi-line text box and a Save button.
/// Returns the trimmed text, or null when dismissed or left empty.
Future<String?> showTextEntrySheet(
  BuildContext context, {
  required String title,
  required String hint,
  String initial = '',
  String saveLabel = 'Save',
  List<String> suggestions = const [],
  int lines = 3,
  bool obscure = false,
}) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: AppColors.neutral100,
  builder: (context) => _TextEntry(
    title: title,
    hint: hint,
    initial: initial,
    saveLabel: saveLabel,
    suggestions: suggestions,
    lines: lines,
    obscure: obscure,
  ),
);

class _TextEntry extends StatefulWidget {
  const _TextEntry({
    required this.title,
    required this.hint,
    required this.initial,
    required this.saveLabel,
    required this.suggestions,
    required this.lines,
    required this.obscure,
  });
  final String title, hint, initial, saveLabel;
  final List<String> suggestions;
  final int lines;
  final bool obscure;

  @override
  State<_TextEntry> createState() => _TextEntryState();
}

class _TextEntryState extends State<_TextEntry> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Up to three earlier phrases containing what has been typed so far.
  List<String> get _matches {
    final q = _controller.text.trim().toLowerCase();
    if (q.length < 2) return const [];
    return widget.suggestions
        .where((s) => s.toLowerCase().contains(q) && s.toLowerCase() != q)
        .take(3)
        .toList();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      0,
      16,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: AppText.h6()),
        const SizedBox(height: 12),
        TextField(
          key: const Key('text-entry'),
          controller: _controller,
          autofocus: true,
          minLines: widget.lines,
          maxLines: widget.lines == 1 ? 1 : 5,
          obscureText: widget.obscure,
          textCapitalization: widget.lines == 1
              ? TextCapitalization.none
              : TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          style: AppText.body(),
          decoration: InputDecoration(hintText: widget.hint),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('text-entry-save'),
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.saveLabel),
        ),
        if (_matches.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Suggested',
            style: AppText.xSmall().copyWith(color: AppColors.neutral500),
          ),
          for (final s in _matches)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: const BorderSide(color: AppColors.neutral200),
                ),
                child: InkWell(
                  // Choosing a suggestion saves it straight away.
                  onTap: () => Navigator.of(context).pop(s),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(s, style: AppText.small()),
                  ),
                ),
              ),
            ),
        ],
      ],
    ),
  );
}
