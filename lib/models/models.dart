// Plain Dart models for SkillSwap. Every model is built from the JSON in
// assets/mock_data.json, so nothing in the UI is hardcoded.

import 'package:flutter/material.dart';

/// Converts a "#RRGGBB" string from the JSON into a Flutter [Color].
Color colorFromHex(String hex) {
  final cleaned = hex.replaceAll('#', '');
  return Color(int.parse('FF$cleaned', radix: 16));
}

/// Returns up to two initials for avatars, e.g. "Priya Nair" -> "PN".
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

/// A person in the neighbourhood (also used for the signed-in user).
class Peer {
  final String id;
  final String name;
  final String area;
  final double distanceKm;
  final Color color;
  final double rating;
  final int swaps;
  final String bio;
  final List<String> teach;
  final List<String> learn;

  const Peer({
    required this.id,
    required this.name,
    required this.area,
    required this.distanceKm,
    required this.color,
    required this.rating,
    required this.swaps,
    required this.bio,
    required this.teach,
    required this.learn,
  });

  factory Peer.fromJson(Map<String, dynamic> json) => Peer(
    id: json['id'] as String,
    name: json['name'] as String,
    area: json['area'] as String,
    distanceKm: (json['distanceKm'] as num).toDouble(),
    color: colorFromHex(json['color'] as String),
    rating: (json['rating'] as num).toDouble(),
    swaps: json['swaps'] as int,
    bio: json['bio'] as String,
    teach: List<String>.from(json['teach'] as List),
    learn: List<String>.from(json['learn'] as List),
  );

  String get initials => initialsOf(name);
  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} km away';
}

/// The signed-in user's profile.
class UserProfile {
  final String id;
  final String name;
  final String college;
  final String area;
  final Color color;
  final String bio;
  final List<String> teach;
  final List<String> learn;
  final int swapsCompleted;

  const UserProfile({
    required this.id,
    required this.name,
    required this.college,
    required this.area,
    required this.color,
    required this.bio,
    required this.teach,
    required this.learn,
    required this.swapsCompleted,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    college: json['college'] as String,
    area: json['area'] as String,
    color: colorFromHex(json['color'] as String),
    bio: json['bio'] as String,
    teach: List<String>.from(json['teach'] as List),
    learn: List<String>.from(json['learn'] as List),
    swapsCompleted: json['swapsCompleted'] as int,
  );

  UserProfile copyWith({
    List<String>? teach,
    List<String>? learn,
    int? swapsCompleted,
  }) => UserProfile(
    id: id,
    name: name,
    college: college,
    area: area,
    color: color,
    bio: bio,
    teach: teach ?? this.teach,
    learn: learn ?? this.learn,
    swapsCompleted: swapsCompleted ?? this.swapsCompleted,
  );

  String get initials => initialsOf(name);
}

/// A skill-swap post shown in the feed.
class SkillPost {
  final String id;
  final String authorId;
  final String authorName;
  final Color authorColor;
  final String skill;
  final String category;
  final String wants;
  final String area;
  final double distanceKm; // 0 for the user's own posts
  final String description;
  final String timeAgo;
  final bool isMine;
  int likes;
  bool liked;
  bool bookmarked;

  SkillPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorColor,
    required this.skill,
    required this.category,
    required this.wants,
    required this.area,
    required this.distanceKm,
    required this.description,
    required this.timeAgo,
    this.isMine = false,
    this.likes = 0,
    this.liked = false,
    this.bookmarked = false,
  });

  /// Builds a post from JSON, looking up the author in [peers].
  factory SkillPost.fromJson(
    Map<String, dynamic> json,
    Map<String, Peer> peers,
  ) {
    final author = peers[json['userId']]!;
    return SkillPost(
      id: json['id'] as String,
      authorId: author.id,
      authorName: author.name,
      authorColor: author.color,
      skill: json['skill'] as String,
      category: json['category'] as String,
      wants: json['wants'] as String,
      area: author.area,
      distanceKm: author.distanceKm,
      description: json['description'] as String,
      timeAgo: json['timeAgo'] as String,
      likes: json['likes'] as int,
    );
  }

  String get initials => initialsOf(authorName);
  String get distanceLabel =>
      isMine ? 'Your post' : '${distanceKm.toStringAsFixed(1)} km away';
}

enum RequestDirection { incoming, outgoing }

/// A swap request, either received from a peer or sent by the user.
class SwapRequest {
  final String id;
  final Peer peer;
  final String offered; // what the peer teaches
  final String wanted; // what the peer wants to learn
  final String message;
  final String timeAgo;
  final RequestDirection direction;

  const SwapRequest({
    required this.id,
    required this.peer,
    required this.offered,
    required this.wanted,
    required this.message,
    required this.timeAgo,
    this.direction = RequestDirection.incoming,
  });

  factory SwapRequest.fromJson(
    Map<String, dynamic> json,
    Map<String, Peer> peers,
  ) => SwapRequest(
    id: json['id'] as String,
    peer: peers[json['userId']]!,
    offered: json['offered'] as String,
    wanted: json['wanted'] as String,
    message: json['message'] as String,
    timeAgo: json['timeAgo'] as String,
  );
}

/// One chat bubble.
class ChatMessage {
  final String text;
  final bool fromMe;
  final String time;

  const ChatMessage({
    required this.text,
    required this.fromMe,
    required this.time,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    text: json['text'] as String,
    fromMe: json['fromMe'] as bool,
    time: json['time'] as String,
  );
}

/// A conversation with one peer.
class ChatThread {
  final String id;
  final Peer peer;
  final List<ChatMessage> messages;
  bool swapCompleted;

  ChatThread({
    required this.id,
    required this.peer,
    required this.messages,
    this.swapCompleted = false,
  });

  factory ChatThread.fromJson(
    Map<String, dynamic> json,
    Map<String, Peer> peers,
  ) => ChatThread(
    id: json['id'] as String,
    peer: peers[json['userId']]!,
    messages: (json['messages'] as List)
        .map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
        .toList(),
  );

  ChatMessage? get last => messages.isEmpty ? null : messages.last;
}
