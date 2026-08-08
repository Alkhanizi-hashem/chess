import 'package:flutter/material.dart';

import 'theme.dart';

class RegaliaMark extends StatelessWidget {
  const RegaliaMark({super.key, this.size = 42});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      border: Border.all(color: RegaliaColors.brass),
      borderRadius: BorderRadius.circular(size * .28),
    ),
    alignment: Alignment.center,
    child: Text(
      'R',
      style: TextStyle(
        color: RegaliaColors.brass,
        fontSize: size * .52,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      leading ?? const RegaliaMark(),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            if (subtitle != null)
              Text(
                subtitle!,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: RegaliaColors.muted),
              ),
          ],
        ),
      ),
    ],
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelLarge?.copyWith(
      color: RegaliaColors.brass,
      letterSpacing: 1.8,
      fontSize: 11,
    ),
  );
}

class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.name,
    this.online = true,
    this.size = 44,
  });
  final String name;
  final bool online;
  final double size;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: RegaliaColors.raised,
          border: Border.all(color: const Color(0xFF385047)),
        ),
        alignment: Alignment.center,
        child: Text(
          name.characters.first.toUpperCase(),
          style: TextStyle(fontSize: size * .38, fontWeight: FontWeight.bold),
        ),
      ),
      if (online)
        Positioned(
          right: -1,
          bottom: 1,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: RegaliaColors.emerald,
              shape: BoxShape.circle,
              border: Border.all(color: RegaliaColors.ink, width: 2),
            ),
          ),
        ),
    ],
  );
}
