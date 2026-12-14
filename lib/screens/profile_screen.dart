// Profile: user details, skill chips, swaps counter and the theme switch.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/skill_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final me = state.me;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        // Header card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            // Fixed brand colours (not theme colours) so the white text
            // keeps strong contrast in both light and dark mode.
            gradient: const LinearGradient(
              colors: [Color(0xFF4F46C8), Color(0xFF8E54E9)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: Colors.white,
                child: InitialsAvatar(
                  initials: me.initials,
                  color: me.color,
                  radius: 40,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                me.name,
                style: weighted(
                  text.titleLarge,
                  FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${me.college} • ${me.area}',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Text(
                me.bio,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Stats row. IntrinsicHeight + stretch keeps all three cards the same
        // height even when one label wraps onto two lines.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.handshake_rounded,
                  value: '${me.swapsCompleted}',
                  label: 'Swaps Completed',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Stat(
                  icon: Icons.forum_rounded,
                  value: '${state.threads.length}',
                  label: 'Active Chats',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Stat(
                  icon: Icons.bookmark_rounded,
                  value: '${state.bookmarkedPosts.length}',
                  label: 'Saved',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        _section(context, 'Skills I Teach', Icons.school_outlined),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in me.teach)
              Chip(
                label: Text(s),
                side: BorderSide.none,
                backgroundColor: scheme.primaryContainer,
                labelStyle: text.labelLarge?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),

        _section(
          context,
          'Skills I Want to Learn',
          Icons.lightbulb_outline_rounded,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in me.learn)
              Chip(
                label: Text(s),
                side: BorderSide.none,
                backgroundColor: scheme.tertiaryContainer,
                labelStyle: text.labelLarge?.copyWith(
                  color: scheme.onTertiaryContainer,
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),

        // Theme toggle
        Card(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            secondary: Icon(
              state.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              color: scheme.primary,
            ),
            title: const Text('Dark mode'),
            subtitle: Text(
              state.isDark ? 'Easy on the eyes' : 'Bright and clear',
            ),
            value: state.isDark,
            onChanged: state.setDark,
          ),
        ),
      ],
    );
  }

  Widget _section(BuildContext context, String title, IconData icon) => Row(
    children: [
      Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Text(
        title,
        style: weighted(
          Theme.of(context).textTheme.titleMedium,
          FontWeight.w700,
        ),
      ),
    ],
  );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Stat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(height: 6),
            Text(value, style: weighted(text.headlineSmall, FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
