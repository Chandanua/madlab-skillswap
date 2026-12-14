// Reusable cards: SkillCard (Home feed) and PeerCard (Explore), plus the small
// helpers both screens share (avatar, category icons, weighted font, SnackBar).

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';

/// Applies [weight] through google_fonts so the matching bundled Poppins file
/// (SemiBold, Bold, ...) is used instead of a synthetic faux-bold.
TextStyle weighted(
  TextStyle? base,
  FontWeight weight, {
  Color? color,
  double? letterSpacing,
}) => GoogleFonts.poppins(
  textStyle: base,
  fontWeight: weight,
  color: color,
  letterSpacing: letterSpacing,
);

/// Coloured circle with initials; keeps the app 100% offline (no images).
class InitialsAvatar extends StatelessWidget {
  final String initials;
  final Color color;
  final double radius;

  const InitialsAvatar({
    super.key,
    required this.initials,
    required this.color,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(
        initials,
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.72,
        ),
      ),
    );
  }
}

/// Icon + colour for each category, shared across screens.
IconData categoryIcon(String category) {
  switch (category) {
    case 'Tech':
      return Icons.code_rounded;
    case 'Design':
      return Icons.palette_outlined;
    case 'Music':
      return Icons.music_note_rounded;
    case 'Languages':
      return Icons.translate_rounded;
    default:
      return Icons.auto_awesome_rounded;
  }
}

/// Shows the right SnackBar after the user taps "Request Swap".
/// Used by both the Home feed and Explore so they always behave identically.
void showSwapFeedback(BuildContext context, SwapStart result, String peerName) {
  if (result == SwapStart.ownPost) return;
  final state = context.read<AppState>();
  final first = peerName.split(' ').first;

  String message;
  SnackBarAction? action;
  switch (result) {
    case SwapStart.sent:
      message = 'Swap request sent to $first!';
      action = SnackBarAction(
        label: 'VIEW',
        onPressed: () => state.openSwaps(SwapsFocus.sent),
      );
    case SwapStart.requestWaiting:
      message = '$first already sent you a request.';
      action = SnackBarAction(
        label: 'REVIEW',
        onPressed: () => state.openSwaps(SwapsFocus.requests),
      );
    case SwapStart.alreadyChatting:
      message = 'You are already swapping with $first.';
      action = SnackBarAction(
        label: 'CHAT',
        onPressed: () => state.openSwaps(SwapsFocus.messages),
      );
    case SwapStart.alreadyRequested:
      message = 'You already asked $first for a swap.';
    case SwapStart.ownPost:
      return;
  }

  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        // A SnackBar with an action stays forever unless this is false.
        persist: false,
      ),
    );
}

// --------------------------------------------------------------- SkillCard

class SkillCard extends StatelessWidget {
  final SkillPost post;

  const SkillCard({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final state = context.read<AppState>();
    // "Requested" is derived from the request list, so it stays correct
    // when a request is cancelled elsewhere.
    final requested = state.hasRequested(post);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author row
            Row(
              children: [
                InitialsAvatar(
                  initials: post.initials,
                  color: post.authorColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        style: weighted(text.titleSmall, FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              '${post.area} • ${post.distanceLabel}',
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  post.timeAgo,
                  style: text.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Category pill
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        categoryIcon(post.category),
                        size: 14,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        post.category,
                        style: weighted(
                          text.labelSmall,
                          FontWeight.w600,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              post.skill,
              style: weighted(text.titleMedium, FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              post.description,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),

            // "Looking for" banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.swap_horiz_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: 'Wants to learn: ',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                        children: [
                          TextSpan(
                            text: post.wants,
                            style: weighted(
                              text.bodySmall,
                              FontWeight.w700,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Actions
            Row(
              children: [
                IconButton(
                  tooltip: 'Like',
                  onPressed: () => state.toggleLike(post),
                  icon: Icon(
                    post.liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: post.liked
                        ? Colors.redAccent
                        : scheme.onSurfaceVariant,
                  ),
                ),
                Text('${post.likes}', style: text.labelLarge),
                IconButton(
                  tooltip: 'Bookmark',
                  onPressed: () {
                    state.toggleBookmark(post);
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 1),
                          content: Text(
                            post.bookmarked
                                ? 'Saved to bookmarks'
                                : 'Removed from bookmarks',
                          ),
                        ),
                      );
                  },
                  icon: Icon(
                    post.bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: post.bookmarked
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    // scaleDown keeps the button inside the card on very
                    // narrow screens instead of overflowing.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: post.isMine
                          ? Chip(
                              avatar: const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              label: const Text('Your post'),
                              side: BorderSide.none,
                              backgroundColor: scheme.surfaceContainerHighest,
                            )
                          : FilledButton.icon(
                              onPressed: requested
                                  ? null
                                  : () => showSwapFeedback(
                                      context,
                                      state.requestSwap(post),
                                      post.authorName,
                                    ),
                              icon: Icon(
                                requested
                                    ? Icons.check_rounded
                                    : Icons.handshake_outlined,
                                size: 18,
                              ),
                              label: Text(
                                requested ? 'Requested' : 'Request Swap',
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- PeerCard

/// A neighbour in Explore: who they are, what they teach and want to learn.
class PeerCard extends StatelessWidget {
  final Peer peer;
  const PeerCard({super.key, required this.peer});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final sent = state.hasSentRequestTo(peer);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InitialsAvatar(
                  initials: peer.initials,
                  color: peer.color,
                  radius: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peer.name,
                        style: weighted(text.titleSmall, FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${peer.area} • ${peer.distanceLabel}',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: Colors.amber.shade600,
                ),
                const SizedBox(width: 2),
                Text(
                  peer.rating.toStringAsFixed(1),
                  style: weighted(text.labelLarge, FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              peer.bio,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            _label(context, 'Teaches'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in peer.teach)
                  _tag(
                    context,
                    s,
                    scheme.primaryContainer,
                    scheme.onPrimaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _label(context, 'Wants to learn'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in peer.learn)
                  _tag(
                    context,
                    s,
                    scheme.tertiaryContainer,
                    scheme.onTertiaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: sent
                    ? null
                    : () => showSwapFeedback(
                        context,
                        state.requestSwapWithPeer(peer),
                        peer.name,
                      ),
                icon: Icon(
                  sent ? Icons.check_rounded : Icons.handshake_outlined,
                  size: 18,
                ),
                label: Text(sent ? 'Requested' : 'Request Swap'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String t) => Text(
    t,
    style: weighted(
      Theme.of(context).textTheme.labelSmall,
      FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      letterSpacing: 0.4,
    ),
  );

  Widget _tag(BuildContext context, String t, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      t,
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w500),
    ),
  );
}
