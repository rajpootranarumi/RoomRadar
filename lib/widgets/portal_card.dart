import 'package:flutter/material.dart';

import '../ui/ui_palette.dart';

class PortalCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const PortalCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: UiPalette.of(context).surface,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),

        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: UiPalette.of(context).primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: UiPalette.of(context).onPrimary, size: 28),
        ),

        title: Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: UiPalette.of(context).text,
          ),
        ),

        subtitle: Text(subtitle),

        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 18,
          color: UiPalette.of(context).primary,
        ),

        onTap: onTap,
      ),
    );
  }
}
