// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../models.dart';
import '../strings.dart';

/// Explains why contacts can't be read and offers the next step.
class PermissionView extends StatelessWidget {
  const PermissionView({
    super.key,
    required this.status,
    required this.strings,
    required this.onRequest,
    required this.onOpenSettings,
  });

  final ContactsPermissionStatus status;
  final MultiContactPickerStrings strings;
  final VoidCallback onRequest;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final action = switch (status) {
      ContactsPermissionStatus.denied => FilledButton(
        onPressed: onRequest,
        child: Text(strings.allowAccess),
      ),
      ContactsPermissionStatus.permanentlyDenied => FilledButton(
        onPressed: onOpenSettings,
        child: Text(strings.openSettings),
      ),
      _ => null,
    };
    return MessageView(
      icon: Icons.contacts_outlined,
      title: strings.deniedTitle,
      message: strings.messageFor(status),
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
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
