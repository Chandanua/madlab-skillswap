// Swaps tab: Requests (accept/decline) and Messages (chat threads),
// plus the conversation screen itself.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/skill_card.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  /// Marks the "Sent" header so a SnackBar "VIEW" can scroll straight to it.
  final _sentKey = GlobalKey();
  int _seenFocusTicket = 0;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Reacts once to AppState.openSwaps() (SnackBar VIEW / REVIEW / CHAT).
  void _handleFocusRequest(AppState state) {
    if (state.swapsFocusTicket == _seenFocusTicket) return;
    _seenFocusTicket = state.swapsFocusTicket;
    final focus = state.swapsFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tabs.index = focus == SwapsFocus.messages ? 1 : 0; // instant switch
      if (focus == SwapsFocus.sent) _scrollToSent(0);
    });
  }

  /// The Requests list is built a frame after the tab switch, so retry a few
  /// frames until the "Sent" header exists.
  void _scrollToSent(int attempt) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _sentKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      } else if (attempt < 4) {
        _scrollToSent(attempt + 1);
      }
    });
  }

  /// After Accept: show the new chat and offer to open it right away.
  void _handleAccepted(ChatThread thread) {
    _tabs.animateTo(1);
    final first = thread.peer.name.split(' ').first;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Swap accepted! Chat with $first is now open.'),
          persist: false,
          action: SnackBarAction(
            label: 'OPEN',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatDetailScreen(thread: thread),
              ),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pending = state.incomingRequests.length;
    _handleFocusRequest(state);

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              'Swaps & Chat',
              style: weighted(
                Theme.of(context).textTheme.headlineSmall,
                FontWeight.w700,
              ),
            ),
          ),
        ),
        TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: pending > 0 ? 'Requests ($pending)' : 'Requests'),
            Tab(text: 'Messages (${state.threads.length})'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _RequestsTab(onAccepted: _handleAccepted, sentKey: _sentKey),
              const _MessagesTab(),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Requests

class _RequestsTab extends StatelessWidget {
  final void Function(ChatThread thread) onAccepted;
  final GlobalKey sentKey;
  const _RequestsTab({required this.onAccepted, required this.sentKey});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final incoming = state.incomingRequests;
    final sent = state.sentRequests;

    if (incoming.isEmpty && sent.isEmpty) {
      return const _EmptyState(
        icon: Icons.inbox_outlined,
        title: 'No pending requests',
        subtitle: 'Requests from nearby learners will show up here.',
      );
    }

    // A plain Column (not a lazy ListView) so every section exists and the
    // "Sent" header can always be scrolled to.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (incoming.isNotEmpty)
            _header(context, 'Received (${incoming.length})'),
          for (final r in incoming) ...[
            _IncomingCard(request: r, onAccepted: onAccepted),
            const SizedBox(height: 12),
          ],
          if (sent.isNotEmpty) ...[
            const SizedBox(height: 4),
            _header(context, 'Sent (${sent.length})', key: sentKey),
            for (final r in sent) ...[
              _SentCard(request: r),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String t, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 10, left: 4),
    child: Text(
      t,
      style: weighted(
        Theme.of(context).textTheme.labelLarge,
        FontWeight.w600,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _IncomingCard extends StatelessWidget {
  final SwapRequest request;
  final void Function(ChatThread thread) onAccepted;
  const _IncomingCard({required this.request, required this.onAccepted});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final peer = request.peer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InitialsAvatar(initials: peer.initials, color: peer.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peer.name,
                        style: weighted(text.titleSmall, FontWeight.w600),
                      ),
                      Text(
                        '${peer.area} • ${peer.distanceLabel}',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  request.timeAgo,
                  style: text.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SwapSummary(
              left: 'They teach',
              leftSkill: request.offered,
              right: 'You teach',
              rightSkill: request.wanted,
            ),
            const SizedBox(height: 10),
            Text(
              '“${request.message}”',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Decline'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                    onPressed: () {
                      state.declineRequest(request);
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'Declined ${peer.name.split(' ').first}\'s request',
                            ),
                          ),
                        );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Accept'),
                    onPressed: () => onAccepted(state.acceptRequest(request)),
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

class _SentCard extends StatelessWidget {
  final SwapRequest request;
  const _SentCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final peer = request.peer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InitialsAvatar(initials: peer.initials, color: peer.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peer.name,
                        style: weighted(text.titleSmall, FontWeight.w600),
                      ),
                      Text(
                        '${peer.area} • ${peer.distanceLabel}',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Chip(
                  label: const Text('Awaiting reply'),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide.none,
                  backgroundColor: scheme.tertiaryContainer,
                  labelStyle: text.labelSmall?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SwapSummary(
              left: 'You teach',
              leftSkill: request.offered,
              right: 'You learn',
              rightSkill: request.wanted,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => state.cancelSentRequest(request),
                child: const Text('Cancel request'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-sided "X teaches / Y teaches" summary strip.
class _SwapSummary extends StatelessWidget {
  final String left, leftSkill, right, rightSkill;
  const _SwapSummary({
    required this.left,
    required this.leftSkill,
    required this.right,
    required this.rightSkill,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    Widget side(String label, String skill, CrossAxisAlignment a) => Expanded(
      child: Column(
        crossAxisAlignment: a,
        children: [
          Text(
            label,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            skill,
            textAlign: a == CrossAxisAlignment.end
                ? TextAlign.end
                : TextAlign.start,
            style: weighted(text.bodyMedium, FontWeight.w700),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          side(left, leftSkill, CrossAxisAlignment.start),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.swap_horiz_rounded, color: scheme.primary),
          ),
          side(right, rightSkill, CrossAxisAlignment.end),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Messages

class _MessagesTab extends StatelessWidget {
  const _MessagesTab();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    if (state.threads.isEmpty) {
      return const _EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No conversations yet',
        subtitle: 'Accept a swap request to start chatting.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: state.threads.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        indent: 76,
        color: scheme.outlineVariant.withValues(alpha: 0.5),
      ),
      itemBuilder: (context, i) {
        final t = state.threads[i];
        final last = t.last;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 4,
          ),
          leading: InitialsAvatar(
            initials: t.peer.initials,
            color: t.peer.color,
            radius: 26,
          ),
          title: Text(
            t.peer.name,
            style: weighted(text.titleSmall, FontWeight.w600),
          ),
          subtitle: Text(
            last == null
                ? 'Say hello!'
                : '${last.fromMe ? 'You: ' : ''}${last.text}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            last?.time ?? '',
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ChatDetailScreen(thread: t)),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: scheme.outline),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Conversation

class ChatDetailScreen extends StatefulWidget {
  final ChatThread thread;
  const ChatDetailScreen({super.key, required this.thread});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int _lastCount = 0;
  double _lastInset = 0;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final value = _input.text;
    if (value.trim().isEmpty) return;
    context.read<AppState>().sendMessage(widget.thread, value);
    _input.clear();
  }

  /// Jumps to the newest message when the chat opens, then animates for
  /// every message that arrives afterwards.
  void _scrollToEnd({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final thread = widget.thread;
    final peer = thread.peer;

    if (thread.messages.length != _lastCount) {
      _scrollToEnd(animate: _lastCount != 0);
      _lastCount = thread.messages.length;
    }
    // When the keyboard opens the list shrinks: keep the newest message visible.
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    if (inset > _lastInset) _scrollToEnd(animate: false);
    _lastInset = inset;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            InitialsAvatar(
              initials: peer.initials,
              color: peer.color,
              radius: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peer.name,
                    style: weighted(text.titleSmall, FontWeight.w600),
                  ),
                  Text(
                    peer.distanceLabel,
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'done') {
                state.completeSwap(thread);
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Swap completed! Your counter went up by one.',
                      ),
                    ),
                  );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'done',
                enabled: !thread.swapCompleted,
                child: Text(
                  thread.swapCompleted
                      ? 'Swap completed'
                      : 'Mark swap as completed',
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              itemCount: thread.messages.length,
              itemBuilder: (_, i) => _Bubble(message: thread.messages[i]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Message ${peer.name.split(' ').first}...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide(
                            color: scheme.primary,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final mine = message.fromMe;
    final bg = mine ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = mine ? scheme.onPrimary : scheme.onSurface;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
        ),
        // IntrinsicWidth makes the bubble hug its text (up to the 76% cap)
        // instead of always stretching to the maximum width.
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message.text, style: text.bodyMedium?.copyWith(color: fg)),
              const SizedBox(height: 3),
              Text(
                message.time,
                textAlign: TextAlign.end,
                style: text.labelSmall?.copyWith(
                  color: fg.withValues(alpha: 0.7),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
