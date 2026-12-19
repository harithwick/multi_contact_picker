// Flutter 3.47 moved Material and Cupertino into their own packages. This
// package keeps importing the SDK libraries so it works on Flutter 3.38 and
// later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import 'parts.dart';
import 'scope.dart';

/// Explains why contacts can't be read and offers the next step.
class PermissionView extends StatelessWidget {
  const PermissionView({
    super.key,
    required this.status,
    required this.onRequest,
    required this.onOpenSettings,
  });

  final ContactsPermissionStatus status;
  final VoidCallback onRequest;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final s = scope.strings;
    final action = switch (status) {
      ContactsPermissionStatus.denied => PickerButton(
        label: s.allowAccess,
        onPressed: onRequest,
      ),
      ContactsPermissionStatus.permanentlyDenied => PickerButton(
        label: s.openSettings,
        onPressed: onOpenSettings,
      ),
      _ => null,
    };
    return MessageView(
      icon: scope.cupertino
          ? CupertinoIcons.person_crop_circle
          : Icons.contacts_outlined,
      title: s.deniedTitle,
      message: s.messageFor(status),
      action: action,
    );
  }
}

/// A centred icon, title, message and optional button.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: colors.inkMuted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style:
                  (scope.cupertino ? text.iosMessageTitle : text.mdTitleMedium)
                      .copyWith(color: colors.ink),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: (scope.cupertino ? text.iosSubhead : text.mdBodyMedium)
                    .copyWith(color: colors.inkMuted),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
