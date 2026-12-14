// The single source of truth for SkillSwap. Loads mock_data.json once and
// keeps everything in memory (no persistence, no network).

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';

/// What happened when the user tried to start a swap (drives the SnackBar).
enum SwapStart {
  sent, // a new outgoing request was created
  alreadyRequested, // an outgoing request to this peer already exists
  requestWaiting, // the peer already sent the user a request
  alreadyChatting, // the user already has an active chat with this peer
  ownPost, // it is the user's own post
}

/// Which part of the Swaps tab should come to the front.
enum SwapsFocus { requests, sent, messages }

class AppState extends ChangeNotifier {
  // ---- Loaded data ----
  bool loaded = false;
  late UserProfile me;
  List<String> categories = [];
  final List<Peer> peers = [];
  final List<SkillPost> posts = [];
  final List<SwapRequest> requests = [];
  final List<ChatThread> threads = [];
  List<String> _autoReplies = [];
  Map<String, String> _templates = {};
  final Map<String, Peer> _peerById = {};

  // ---- UI state ----
  ThemeMode themeMode = ThemeMode.light;
  int tabIndex = 0;
  String selectedCategory = 'All';

  /// One-shot signal for the Swaps tab: [openSwaps] bumps the ticket and the
  /// screen reacts once, so normal tab switching is never affected.
  SwapsFocus swapsFocus = SwapsFocus.requests;
  int swapsFocusTicket = 0;

  final Random _rng = Random();
  int _idCounter = 0;

  /// Reads assets/mock_data.json once at startup.
  Future<void> load() async {
    final raw = await rootBundle.loadString('assets/mock_data.json');
    final data = json.decode(raw) as Map<String, dynamic>;

    categories = List<String>.from(data['categories'] as List);
    me = UserProfile.fromJson(data['currentUser'] as Map<String, dynamic>);
    _autoReplies = List<String>.from(data['autoReplies'] as List);
    _templates = Map<String, String>.from(data['templates'] as Map);

    for (final p in data['peers'] as List) {
      final peer = Peer.fromJson(p as Map<String, dynamic>);
      peers.add(peer);
      _peerById[peer.id] = peer;
    }
    for (final p in data['posts'] as List) {
      posts.add(SkillPost.fromJson(p as Map<String, dynamic>, _peerById));
    }
    for (final r in data['requests'] as List) {
      requests.add(SwapRequest.fromJson(r as Map<String, dynamic>, _peerById));
    }
    for (final c in data['chats'] as List) {
      threads.add(ChatThread.fromJson(c as Map<String, dynamic>, _peerById));
    }
    loaded = true;
    notifyListeners();
  }

  // ---- Theme & navigation ----
  bool get isDark => themeMode == ThemeMode.dark;

  void setDark(bool value) {
    themeMode = value ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void setTab(int index) {
    tabIndex = index;
    notifyListeners();
  }

  /// Jumps to the Swaps tab and brings the requested section to the front.
  void openSwaps(SwapsFocus focus) {
    swapsFocus = focus;
    swapsFocusTicket++;
    tabIndex = 3;
    notifyListeners();
  }

  // ---- Feed ----
  void setCategory(String category) {
    selectedCategory = category;
    notifyListeners();
  }

  /// Posts for the feed, filtered by the selected category chip.
  List<SkillPost> get feedPosts => selectedCategory == 'All'
      ? List.unmodifiable(posts)
      : posts.where((p) => p.category == selectedCategory).toList();

  List<SkillPost> get bookmarkedPosts =>
      posts.where((p) => p.bookmarked).toList();

  void toggleLike(SkillPost post) {
    post.liked = !post.liked;
    post.likes += post.liked ? 1 : -1;
    notifyListeners();
  }

  void toggleBookmark(SkillPost post) {
    post.bookmarked = !post.bookmarked;
    notifyListeners();
  }

  /// Adds a new post at the top of the feed and jumps to the Feed tab.
  void addPost({
    required String skill,
    required String category,
    required String wants,
    required String area,
    String description = '',
  }) {
    posts.insert(
      0,
      SkillPost(
        id: 'new_${_idCounter++}',
        authorId: me.id,
        authorName: me.name,
        authorColor: me.color,
        skill: skill,
        category: category,
        wants: wants,
        area: area,
        distanceKm: 0,
        description: description.isEmpty
            ? _fill(_templates['postDescription']!, {
                'skill': skill,
                'wants': wants,
              })
            : description,
        timeAgo: 'Just now',
        isMine: true,
      ),
    );
    // Keep the profile in sync: the new skills appear as chips there too.
    me = me.copyWith(
      teach: _withSkill(me.teach, skill),
      learn: _withSkill(me.learn, wants),
    );
    selectedCategory = 'All';
    tabIndex = 0;
    notifyListeners();
  }

  // ---- Swap requests ----
  List<SwapRequest> get incomingRequests =>
      requests.where((r) => r.direction == RequestDirection.incoming).toList();

  List<SwapRequest> get sentRequests =>
      requests.where((r) => r.direction == RequestDirection.outgoing).toList();

  /// True once the user has an outgoing request to this peer. Derived from
  /// the request list, so cancelling a request resets every "Requested" button.
  bool hasSentRequestTo(Peer peer) => requests.any(
    (r) => r.peer.id == peer.id && r.direction == RequestDirection.outgoing,
  );

  bool hasRequested(SkillPost post) {
    final peer = _peerById[post.authorId];
    return peer != null && hasSentRequestTo(peer);
  }

  /// The user taps "Request Swap" on a post.
  SwapStart requestSwap(SkillPost post) {
    final peer = _peerById[post.authorId];
    if (post.isMine || peer == null) return SwapStart.ownPost;
    return _startSwap(peer, wanted: post.skill);
  }

  /// Sends a request straight to a peer from the Explore screen.
  SwapStart requestSwapWithPeer(Peer peer) =>
      _startSwap(peer, wanted: peer.teach.first);

  /// Creates an outgoing request unless the user is already connected to
  /// [peer] in some way (pending request, request received, or active chat).
  SwapStart _startSwap(Peer peer, {required String wanted}) {
    if (hasSentRequestTo(peer)) return SwapStart.alreadyRequested;
    if (requests.any(
      (r) => r.peer.id == peer.id && r.direction == RequestDirection.incoming,
    )) {
      return SwapStart.requestWaiting;
    }
    final thread = threadFor(peer.id);
    if (thread != null && !thread.swapCompleted) {
      return SwapStart.alreadyChatting;
    }

    final offered = _skillToOffer(peer);
    requests.add(
      SwapRequest(
        id: 'out_${_idCounter++}',
        peer: peer,
        offered: offered,
        wanted: wanted,
        message: _fill(_templates['swapRequest']!, {
          'name': peer.name.split(' ').first,
          'skill': wanted,
          'offered': offered,
        }),
        timeAgo: 'Just now',
        direction: RequestDirection.outgoing,
      ),
    );
    notifyListeners();
    return SwapStart.sent;
  }

  void cancelSentRequest(SwapRequest request) {
    requests.remove(request);
    notifyListeners();
  }

  /// Accepting moves the peer into active chats and returns the thread.
  ChatThread acceptRequest(SwapRequest request) {
    requests.remove(request);
    // Safety net: never keep a pending outgoing request to a connected peer.
    requests.removeWhere(
      (r) =>
          r.peer.id == request.peer.id &&
          r.direction == RequestDirection.outgoing,
    );
    var thread = threadFor(request.peer.id);
    if (thread == null) {
      thread = ChatThread(
        id: 'chat_${_idCounter++}',
        peer: request.peer,
        messages: [],
      );
      threads.insert(0, thread);
    } else {
      threads.remove(thread);
      threads.insert(0, thread);
    }
    thread.swapCompleted = false; // a new swap with this peer starts now
    thread.messages.add(
      ChatMessage(
        text: _fill(_templates['swapAccepted']!, {
          'offered': request.offered,
          'wanted': request.wanted,
        }),
        fromMe: true,
        time: _now(),
      ),
    );
    notifyListeners();
    return thread;
  }

  void declineRequest(SwapRequest request) {
    requests.remove(request);
    notifyListeners();
  }

  // ---- Chat ----
  ChatThread? threadFor(String peerId) {
    for (final t in threads) {
      if (t.peer.id == peerId) return t;
    }
    return null;
  }

  /// Sends a message and schedules a friendly mock reply.
  void sendMessage(ChatThread thread, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    thread.messages.add(ChatMessage(text: trimmed, fromMe: true, time: _now()));
    // Move the active conversation to the top of the list.
    threads.remove(thread);
    threads.insert(0, thread);
    notifyListeners();

    Timer(Duration(milliseconds: 1200 + _rng.nextInt(800)), () {
      thread.messages.add(
        ChatMessage(
          text: _autoReplies[_rng.nextInt(_autoReplies.length)],
          fromMe: false,
          time: _now(),
        ),
      );
      notifyListeners();
    });
  }

  /// Marks a swap as done and bumps the "Swaps Completed" counter.
  void completeSwap(ChatThread thread) {
    if (thread.swapCompleted) return;
    thread.swapCompleted = true;
    me = me.copyWith(swapsCompleted: me.swapsCompleted + 1);
    thread.messages.add(
      ChatMessage(
        text: _templates['swapCompleted']!,
        fromMe: true,
        time: _now(),
      ),
    );
    notifyListeners();
  }

  // ---- Explore ----
  /// Peers matching [query] on name, skills or area, nearest first.
  List<Peer> searchPeers(String query) {
    final q = query.trim().toLowerCase();
    final result = peers.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.area.toLowerCase().contains(q) ||
          p.teach.any((s) => s.toLowerCase().contains(q)) ||
          p.learn.any((s) => s.toLowerCase().contains(q));
    }).toList()..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return result;
  }

  // ---- Helpers ----

  /// What the user offers in return: a skill they teach that [peer] wants to
  /// learn, otherwise their first skill.
  String _skillToOffer(Peer peer) {
    for (final t in me.teach) {
      if (peer.learn.any((l) => l.toLowerCase() == t.toLowerCase())) return t;
    }
    return me.teach.isNotEmpty ? me.teach.first : 'a skill';
  }

  /// Replaces {placeholders} in a JSON template.
  String _fill(String template, Map<String, String> values) {
    var out = template;
    values.forEach((key, value) => out = out.replaceAll('{$key}', value));
    return out;
  }

  /// Returns [list] plus [skill], unless it is already there (ignoring case).
  List<String> _withSkill(List<String> list, String skill) =>
      list.any((s) => s.toLowerCase() == skill.toLowerCase())
      ? list
      : [...list, skill];

  String _now() {
    final t = TimeOfDay.now();
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }
}
