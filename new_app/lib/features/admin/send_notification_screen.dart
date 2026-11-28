import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/header_scaffold.dart';
import '../../data/teaching_providers.dart';
import '../../domain/models/models.dart';
import '../auth/auth_controller.dart';

/// Figma: "Lead teacher / Send notification". The message goes to the
/// teachers and lead teachers of the chosen schools, into their in-app
/// notification list.
class SendNotificationScreen extends ConsumerStatefulWidget {
  const SendNotificationScreen({super.key});

  @override
  ConsumerState<SendNotificationScreen> createState() => _SendState();
}

class _SendState extends ConsumerState<SendNotificationScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _schoolIds = <String>{};
  bool _seeded = false;
  bool _showErrors = false;
  bool _sending = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentEducatorProvider);
    final schools = ref.watch(mySchoolsProvider).value ?? const <School>[];
    if (me == null) return const SizedBox.shrink();
    // With a single school there is nothing to choose.
    if (!_seeded && schools.length == 1) {
      _schoolIds.add(schools.first.id);
      _seeded = true;
    }
    final recipients = {
      for (final id in _schoolIds)
        ...ref.watch(schoolTeachersProvider(id)).map((t) => t.id),
    }..remove(me.id);

    final noSchool = _schoolIds.isEmpty;
    final noSubject = _subject.text.trim().isEmpty;
    final noMessage = _message.text.trim().isEmpty;

    Future<void> send() async {
      if (noSchool || noSubject || noMessage) {
        setState(() => _showErrors = true);
        return;
      }
      setState(() => _sending = true);
      await ref
          .read(teachingRepositoryProvider)
          .sendNotification(
            sender: me,
            recipientIds: recipients.toList(),
            subject: _subject.text,
            message: _message.text,
            now: ref.read(clockProvider)(),
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Sent to ${recipients.length} '
              'teacher${recipients.length == 1 ? '' : 's'}.',
            ),
          ),
        );
      context.go('/home/admin');
    }

    return HeaderScaffold(
      title: 'Send notification',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Send a notification to teachers', style: AppText.h5()),
          const SizedBox(height: 8),
          Text(
            'Select school(s) and write a message to send a notification to '
            'teachers of selected school.',
            style: AppText.body(),
          ),
          const SizedBox(height: 24),
          FieldLabel('School', error: _showErrors && noSchool),
          Wrap(
            spacing: 8,
            children: [
              for (final s in schools)
                FilterChip(
                  key: Key('notify-school-${s.id}'),
                  label: Text(s.name),
                  selected: _schoolIds.contains(s.id),
                  selectedColor: AppColors.primary100,
                  checkmarkColor: AppColors.primary500,
                  onSelected: (on) => setState(
                    () => on ? _schoolIds.add(s.id) : _schoolIds.remove(s.id),
                  ),
                ),
            ],
          ),
          if (_showErrors && noSchool)
            Text(
              'Please select a School',
              style: AppText.xSmall().copyWith(color: AppColors.error500),
            ),
          if (!noSchool)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'This will reach ${recipients.length} '
                'teacher${recipients.length == 1 ? '' : 's'}.',
                key: const Key('notify-reach'),
                style: AppText.small().copyWith(color: AppColors.neutral500),
              ),
            ),
          const SizedBox(height: 20),
          AppTextField(
            key: const Key('notify-subject'),
            label: 'Subject',
            hint: 'Type notification subject',
            controller: _subject,
            errorText: _showErrors && noSubject
                ? 'Please enter a Subject'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          FieldLabel('Message', error: _showErrors && noMessage),
          TextField(
            key: const Key('notify-message'),
            controller: _message,
            onChanged: (_) => setState(() {}),
            minLines: 4,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.body(),
            decoration: InputDecoration(
              hintText: 'Type message',
              errorText: _showErrors && noMessage
                  ? 'Please enter a Message'
                  : null,
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('notify-send'),
            onPressed: _sending ? null : send,
            child: const Text('Send a notification'),
          ),
        ],
      ),
    );
  }
}
