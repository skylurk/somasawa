import 'package:flutter/material.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/header_scaffold.dart';

/// Honest stand-in for features that are designed but not built yet.
/// Every call site is a to-do; search for `showComingLater` and
/// `ComingLaterTab` to find what is still missing.
void showComingLater(BuildContext context, String feature) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$feature is not built yet.')));
}

class ComingLaterTab extends StatelessWidget {
  const ComingLaterTab({super.key, required this.title, required this.phase});

  final String title;
  final String phase;

  @override
  Widget build(BuildContext context) => HeaderScaffold(
    title: title,
    body: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        '$title is not built yet. It is planned for $phase.',
        style: AppText.body(),
      ),
    ),
  );
}
