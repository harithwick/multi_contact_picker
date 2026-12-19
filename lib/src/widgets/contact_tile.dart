// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import 'contact_avatar.dart';

/// The default row for a contact.
class ContactTile extends StatelessWidget {
  const ContactTile({
    super.key,
    required this.contact,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.thumbnail,
    this.avatarColor,
    this.enabled = true,
  });

  final PickerContact contact;
  final bool selected;
  final VoidCallback onTap;
  final String? subtitle;
  final Future<Uint8List?>? thumbnail;
  final Color? avatarColor;

  /// False when the selection limit is reached and this row is not selected.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      label: subtitle == null
          ? contact.displayName
          : '${contact.displayName}, $subtitle',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? scheme.secondaryContainer.withValues(alpha: 0.5)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Opacity(
                  opacity: enabled ? 1 : 0.5,
                  child: ContactAvatar(
                    contact: contact,
                    thumbnail: thumbnail,
                    backgroundColor: avatarColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: enabled ? null : theme.disabledColor,
                          fontStyle: contact.hasName ? null : FontStyle.italic,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Checkbox(
                  value: selected,
                  // Stays tappable at the limit so the user hears why nothing happened.
                  onChanged: (_) => onTap(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
