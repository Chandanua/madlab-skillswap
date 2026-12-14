// Home feed: category chips + scrollable list of skill-swap cards.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/skill_card.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _scroll = ScrollController();
  String? _lastTopId;
  String? _lastCategory;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The feed stays mounted when the user switches tabs, so it keeps its scroll
  /// position. When the list changes underneath (a new post was added, or a
  /// different category was picked) scroll back to the first card so the
  /// change is actually visible.
  void _resetScrollIfListChanged(AppState state, List<SkillPost> posts) {
    final topId = posts.isEmpty ? null : posts.first.id;
    final changed =
        _lastCategory != null &&
        (topId != _lastTopId || state.selectedCategory != _lastCategory);
    _lastTopId = topId;
    _lastCategory = state.selectedCategory;
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients && _scroll.offset > 0) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final chips = ['All', ...state.categories];
    final posts = state.feedPosts;
    _resetScrollIfListChanged(state, posts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.swap_calls_rounded, color: scheme.onPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SkillSwap',
                      style: weighted(text.titleLarge, FontWeight.w700),
                    ),
                    Text(
                      'Near ${state.me.area}',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Saved posts',
                icon: Badge(
                  isLabelVisible: state.bookmarkedPosts.isNotEmpty,
                  label: Text('${state.bookmarkedPosts.length}'),
                  child: const Icon(Icons.bookmarks_outlined),
                ),
                onPressed: () => _showSaved(context),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final label = chips[i];
              return FilterChip(
                label: Text(label),
                avatar: i == 0 ? null : Icon(categoryIcon(label), size: 16),
                selected: state.selectedCategory == label,
                showCheckmark: false,
                onSelected: (_) => state.setCategory(label),
              );
            },
          ),
        ),
        Expanded(
          child: posts.isEmpty
              ? Center(
                  child: Text(
                    'No posts in this category yet.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                )
              : ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => SkillCard(post: posts[i]),
                ),
        ),
      ],
    );
  }

  /// Bottom sheet listing bookmarked posts.
  void _showSaved(BuildContext context) {
    final state = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        final saved = state.bookmarkedPosts;
        return SafeArea(
          child: saved.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nothing saved yet. Tap the bookmark icon on a post.',
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in saved)
                      ListTile(
                        leading: InitialsAvatar(
                          initials: p.initials,
                          color: p.authorColor,
                          radius: 20,
                        ),
                        title: Text(p.skill),
                        subtitle: Text('${p.authorName} • ${p.area}'),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
