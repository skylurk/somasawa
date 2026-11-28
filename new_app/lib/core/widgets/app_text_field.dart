import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Labelled text field: the label sits above the box, as in the designs.
/// With [obscure] it shows the eye toggle used on the password fields.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.obscure = false,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.enabled = true,
    this.suggestions = true,
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final bool obscure;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  /// Turn off for usernames and codes, which keyboards must not "correct".
  final bool suggestions;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(widget.label, style: AppText.small(AppText.medium)),
      const SizedBox(height: 4),
      TextField(
        controller: widget.controller,
        enabled: widget.enabled,
        obscureText: _hidden,
        enableSuggestions: widget.suggestions && !widget.obscure,
        textCapitalization: TextCapitalization.none,
        autocorrect: false,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        style: AppText.body(),
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: widget.errorText,
          suffixIcon: widget.obscure
              ? IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  tooltip: _hidden ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidden
                        ? Symbols.visibility_rounded
                        : Symbols.visibility_off_rounded,
                    fill: 1,
                    color: AppColors.neutral500,
                  ),
                )
              : null,
        ),
      ),
    ],
  );
}
