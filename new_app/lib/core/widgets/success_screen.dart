import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Full-screen blue confirmation ("Successfully submitted attendance",
/// "Successfully clocked out").
class SuccessScreen extends StatelessWidget {
  const SuccessScreen({
    super.key,
    required this.title,
    this.headline,
    this.detail,
    this.columns = const [],
    required this.onDone,
    this.doneLabel = 'Back to Home',
    this.doneKey = const Key('success-done'),
  });

  final String title;
  final String? headline;
  final String? detail;

  /// Value/label pairs shown side by side (clock in / clock out times).
  final List<({String value, String label})> columns;
  final VoidCallback onDone;
  final String doneLabel;
  final Key doneKey;

  /// Pushes the screen above the tab bar and returns when it is dismissed.
  static Future<void> show(
    BuildContext context, {
    required String title,
    String? headline,
    String? detail,
    List<({String value, String label})> columns = const [],
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (context) => SuccessScreen(
        title: title,
        headline: headline,
        detail: detail,
        columns: columns,
        onDone: () => Navigator.of(context).pop(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.primary500,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Symbols.check_circle_rounded,
              size: 140,
              color: AppColors.white,
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.h3(AppText.bold).copyWith(color: AppColors.white),
            ),
            const SizedBox(height: 32),
            if (columns.isNotEmpty)
              Row(
                children: [
                  for (final c in columns)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            c.value,
                            style: AppText.h5().copyWith(
                              color: AppColors.white,
                            ),
                          ),
                          Text(
                            c.label,
                            style: AppText.body().copyWith(
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            if (headline != null)
              Text(
                headline!,
                textAlign: TextAlign.center,
                style: AppText.h5().copyWith(color: AppColors.white),
              ),
            if (detail != null)
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: AppText.body().copyWith(color: AppColors.white),
              ),
            const SizedBox(height: 40),
            OutlinedButton(
              key: doneKey,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.white),
              ),
              onPressed: onDone,
              child: Text(doneLabel),
            ),
          ],
        ),
      ),
    ),
  );
}
