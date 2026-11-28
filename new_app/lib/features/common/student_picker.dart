import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/form_widgets.dart';
import '../../domain/models/models.dart';

/// Search box that suggests students as you type.
/// With [onCreate], an "Add: name" row creates a new student.
class StudentSearchField extends StatefulWidget {
  const StudentSearchField({
    super.key,
    required this.label,
    required this.hint,
    required this.candidates,
    required this.onPick,
    this.onCreate,
  });

  final String label;
  final String hint;

  /// Students that can still be picked (already-chosen ones removed).
  final List<Student> candidates;
  final ValueChanged<Student> onPick;
  final Future<void> Function(String fullName)? onCreate;

  @override
  State<StudentSearchField> createState() => _StudentSearchFieldState();
}

class _StudentSearchFieldState extends State<StudentSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.trim().toLowerCase();
    final matches = q.isEmpty
        ? const <Student>[]
        : widget.candidates
              .where((s) => s.fullName.toLowerCase().contains(q))
              .take(5)
              .toList();
    final exact = widget.candidates.any((s) => s.fullName.toLowerCase() == q);

    Widget row(Widget child, VoidCallback onTap, {Key? key}) => InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(
            left: BorderSide(color: AppColors.neutral400),
            right: BorderSide(color: AppColors.neutral400),
            bottom: BorderSide(color: AppColors.neutral400),
          ),
        ),
        child: child,
      ),
    );

    void clear() => setState(_controller.clear);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(widget.label),
        TextField(
          controller: _controller,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.words,
          style: AppText.body(),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: const Icon(
              Symbols.search_rounded,
              color: AppColors.primary500,
            ),
          ),
        ),
        for (final s in matches)
          row(Text(s.fullName, style: AppText.body()), () {
            widget.onPick(s);
            clear();
          }, key: Key('suggest-${s.id}')),
        if (widget.onCreate != null && q.isNotEmpty && !exact)
          row(
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Add: ',
                    style: AppText.body().copyWith(color: AppColors.primary400),
                  ),
                  TextSpan(
                    text: _controller.text.trim(),
                    style: AppText.body(),
                  ),
                ],
              ),
            ),
            () async {
              final name = _controller.text.trim();
              clear();
              await widget.onCreate!(name);
            },
            key: const Key('suggest-add'),
          ),
      ],
    );
  }
}

/// One selected student with a remove (bin) button, as in "Add students".
class StudentRow extends StatelessWidget {
  const StudentRow({super.key, required this.name, this.onRemove, this.onTap});
  final String name;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: AppColors.neutral200),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: [
              if (onRemove == null) ...[
                const CircleAvatar(
                  radius: 12,
                  backgroundColor: AppColors.primary50,
                  child: Icon(
                    Symbols.person_rounded,
                    size: 16,
                    fill: 1,
                    color: AppColors.primary500,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(name, style: AppText.body()),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Remove $name',
                  icon: const Icon(
                    Symbols.delete_rounded,
                    fill: 1,
                    size: 20,
                    color: AppColors.black,
                  ),
                )
              else if (onTap != null)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Symbols.chevron_right_rounded),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
