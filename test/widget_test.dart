// Widget tests that drive the real app (real mock_data.json, real AppState).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:skillswap/main.dart';
import 'package:skillswap/state/app_state.dart';

/// Loads the JSON asset (real file IO, hence runAsync) and pumps the app.
Future<AppState> pumpApp(
  WidgetTester tester, {
  Size logicalSize = const Size(411, 890),
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = logicalSize;
  addTearDown(tester.view.reset);

  final state = AppState();
  await tester.runAsync(state.load);
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const SkillSwapApp(),
    ),
  );
  // Load the bundled Poppins files (real file IO) so text is measured with
  // the real font, not the blocky test font. Overflow checks then match a phone.
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
  return state;
}

Future<void> goToTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Lets a SnackBar slide in completely (its dismiss timer starts afterwards).
Future<void> showSnack(WidgetTester tester) => tester.pumpAndSettle();

/// Waits past the 4 s dismiss timer and lets the exit animation finish.
Future<void> expireSnackBars(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// Opens the Swaps tab on its Messages sub-tab.
Future<void> openMessages(WidgetTester tester) async {
  await goToTab(tester, 'Swaps');
  await tester.tap(find.textContaining('Messages'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('loads mock data and shows the feed', (tester) async {
    final state = await pumpApp(tester);
    expect(state.loaded, isTrue);
    expect(state.posts.length, greaterThanOrEqualTo(10));
    expect(find.text('SkillSwap'), findsWidgets);
    expect(find.text(state.posts.first.skill), findsOneWidget);
    expect(find.byType(FilterChip), findsNWidgets(5)); // All + 4 categories
  });

  testWidgets('seed data is consistent: no feed author is already connected', (
    tester,
  ) async {
    // Request Swap must always create a request on a fresh feed.
    final state = await pumpApp(tester);
    final connected = {
      ...state.incomingRequests.map((r) => r.peer.id),
      ...state.threads.map((t) => t.peer.id),
    };
    for (final post in state.posts) {
      expect(
        connected.contains(post.authorId),
        isFalse,
        reason: '${post.authorName} has a post AND an open request/chat',
      );
    }
  });

  testWidgets('category chips filter the feed', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Music'));
    await tester.pumpAndSettle();
    expect(state.selectedCategory, 'Music');
    expect(state.feedPosts.every((p) => p.category == 'Music'), isTrue);
    expect(find.text('Acoustic Guitar'), findsOneWidget);
    expect(find.text('UI Design in Figma'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('chip labels have a readable colour (dark=$dark)', (
      tester,
    ) async {
      // Regression: a colour-less labelStyle painted chip text white.
      final state = await pumpApp(tester);
      state.setDark(dark);
      await tester.pumpAndSettle();
      for (final label in ['All', 'Tech', 'Music']) {
        final color = DefaultTextStyle.of(
          tester.element(find.text(label).first),
        ).style.color;
        expect(color, isNotNull, reason: '$label chip has no text colour');
        final luminance = color!.computeLuminance();
        if (dark) {
          expect(luminance, greaterThan(0.4), reason: '$label too dark');
        } else {
          expect(luminance, lessThan(0.4), reason: '$label too light');
        }
      }
    });
  }

  testWidgets('like and bookmark toggles update state', (tester) async {
    final state = await pumpApp(tester);
    final post = state.posts.first;
    final before = post.likes;

    await tester.tap(find.byTooltip('Like').first);
    await tester.pump();
    expect(post.liked, isTrue);
    expect(post.likes, before + 1);

    await tester.tap(find.byTooltip('Like').first);
    await tester.pump();
    expect(post.liked, isFalse);
    expect(post.likes, before);

    await tester.tap(find.byTooltip('Bookmark').first);
    await tester.pump();
    expect(post.bookmarked, isTrue);
    expect(state.bookmarkedPosts, contains(post));
  });

  testWidgets('Request Swap adds a request; the SnackBar goes away by itself', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final sentBefore = state.sentRequests.length;

    await tester.tap(find.text('Request Swap').first);
    await showSnack(tester);

    expect(state.sentRequests.length, sentBefore + 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Requested'), findsWidgets);

    // Regression: a SnackBar with an action used to stay on screen forever.
    await expireSnackBars(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('SnackBar VIEW opens Requests and scrolls to the Sent card', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    // Park the Swaps tab on Messages first: VIEW must still land on Requests.
    await openMessages(tester);
    await goToTab(tester, 'Home');

    await tester.tap(find.text('Request Swap').first);
    await showSnack(tester);
    await tester.tap(find.text('VIEW'));
    await tester.pumpAndSettle();

    expect(state.tabIndex, 3);
    final sentHeader = find.text('Sent (1)');
    expect(sentHeader, findsOneWidget);
    final rect = tester.getRect(sentHeader);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(890));
  });

  testWidgets('Explore filters by skill/area and sorts by distance', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await goToTab(tester, 'Explore');

    final all = state.searchPeers('');
    for (var i = 1; i < all.length; i++) {
      expect(all[i].distanceKm >= all[i - 1].distanceKm, isTrue);
    }

    await tester.enterText(find.byType(TextField), 'guitar');
    await tester.pumpAndSettle();
    final result = state.searchPeers('guitar');
    expect(result, isNotEmpty);
    expect(result.length, lessThan(all.length));
    expect(find.text('Rohan Kapoor'), findsOneWidget);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzzz-nothing');
    await tester.pumpAndSettle();
    expect(find.textContaining('No peers match'), findsOneWidget);
  });

  testWidgets('Explore uses correct singular/plural wording', (tester) async {
    await pumpApp(tester);
    await goToTab(tester, 'Explore');
    await tester.enterText(find.byType(TextField), 'Kavya');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 peer •'), findsOneWidget);
    expect(find.textContaining('1 peers'), findsNothing);
  });

  testWidgets(
    'Request Swap on a connected peer explains instead of duplicating',
    (tester) async {
      final state = await pumpApp(tester);
      await goToTab(tester, 'Explore');
      final before = state.requests.length;

      // Kavya already sent the user a request.
      await tester.enterText(find.byType(TextField), 'Kavya');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request Swap'));
      await showSnack(tester);
      expect(find.textContaining('already sent you a request'), findsOneWidget);
      expect(state.requests.length, before);
      await expireSnackBars(tester);

      // Meghana is already an active chat.
      await tester.enterText(find.byType(TextField), 'Meghana');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request Swap'));
      await showSnack(tester);
      expect(find.textContaining('already swapping with'), findsOneWidget);
      expect(state.requests.length, before);
      await expireSnackBars(tester);
    },
  );

  testWidgets('offered skill is one the user teaches and the peer wants', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    // Priya (first card) wants to learn Flutter, which the user teaches.
    await tester.tap(find.text('Request Swap').first);
    await showSnack(tester);
    final request = state.sentRequests.single;
    expect(request.offered, 'Flutter');
    expect(state.me.teach, contains(request.offered));
    await expireSnackBars(tester);
  });

  testWidgets('posting a skill adds it to the top of the feed and opens Home', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await goToTab(tester, 'Post');

    // Submitting an empty form shows validation errors and posts nothing.
    final count = state.posts.length;
    await tester.ensureVisible(find.text('Post to feed'));
    await tester.tap(find.text('Post to feed'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a skill you can teach'), findsOneWidget);
    expect(state.posts.length, count);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Skill I can teach'),
      'Home Cooking',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Skill I want to learn'),
      'Photography',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Design').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Post to feed'));
    await tester.tap(find.text('Post to feed'));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(state.posts.length, count + 1);
    expect(state.posts.first.skill, 'Home Cooking');
    expect(state.posts.first.category, 'Design');
    expect(state.posts.first.isMine, isTrue);
    expect(state.tabIndex, 0);
    expect(state.me.teach, contains('Home Cooking'));
    expect(find.text('Home Cooking'), findsOneWidget);
  });

  testWidgets('validation messages disappear once the field is fixed', (
    tester,
  ) async {
    await pumpApp(tester);
    await goToTab(tester, 'Post');
    await tester.ensureVisible(find.text('Post to feed'));
    await tester.tap(find.text('Post to feed'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a skill you can teach'), findsOneWidget);
    expect(find.text('Please pick a category'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Skill I can teach'),
      'Cooking',
    );
    await tester.pumpAndSettle();
    expect(find.text('Please enter a skill you can teach'), findsNothing);
    // The untouched fields keep their messages.
    expect(find.text('Please pick a category'), findsOneWidget);
  });

  testWidgets('a new post scrolls a scrolled-down feed back to the top', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    // Scroll the feed down so the first cards are far off screen.
    await tester.drag(find.byType(ListView).last, const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text(state.posts.first.skill), findsNothing);

    await goToTab(tester, 'Post');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Skill I can teach'),
      'Home Cooking',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Skill I want to learn'),
      'Photography',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Design').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Post to feed'));
    await tester.tap(find.text('Post to feed'));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // Regression: the new card used to be hidden above the old scroll offset.
    final card = find.text('Home Cooking');
    expect(card, findsOneWidget);
    expect(tester.getRect(card).top, greaterThanOrEqualTo(0));
  });

  testWidgets('accepting a request moves the peer into Messages', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final request = state.incomingRequests.first;
    final threadsBefore = state.threads.length;
    expect(state.threadFor(request.peer.id), isNull);

    await goToTab(tester, 'Swaps');
    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();

    expect(state.requests.contains(request), isFalse);
    expect(state.threads.length, threadsBefore + 1);
    expect(state.threads.first.peer.id, request.peer.id);
    // The tab switched to Messages, so the new chat is listed ...
    expect(find.text(request.peer.name), findsOneWidget);
    // ... and the SnackBar offers to open it right away.
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Send message'), findsOneWidget); // chat is open
  });

  testWidgets('declining removes the request without creating a chat', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final incoming = state.incomingRequests.length;
    final threads = state.threads.length;

    await goToTab(tester, 'Swaps');
    await tester.tap(find.text('Decline').first);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(state.incomingRequests.length, incoming - 1);
    expect(state.threads.length, threads);
  });

  testWidgets('sending a chat message updates the conversation', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await openMessages(tester);

    final thread = state.threads.first;
    final before = thread.messages.length;
    await tester.tap(find.text(thread.peer.name));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'See you at 4 pm!');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    expect(find.text('See you at 4 pm!'), findsOneWidget);
    expect(thread.messages.length, before + 1);

    // The mock peer answers after a short delay.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(thread.messages.length, before + 2);
    expect(thread.messages.last.fromMe, isFalse);
  });

  testWidgets('short chat messages get a short bubble', (tester) async {
    final state = await pumpApp(tester);
    await openMessages(tester);
    await tester.tap(find.text(state.threads.first.peer.name));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();

    final bubble = find
        .ancestor(of: find.text('Hi'), matching: find.byType(Container))
        .first;
    // Regression: every bubble used to stretch to 76% of the screen (312dp).
    expect(tester.getSize(bubble).width, lessThan(150));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('profile shows data and the dark mode switch works', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await goToTab(tester, 'Profile');

    expect(find.text(state.me.name), findsOneWidget);
    expect(find.text('Swaps Completed'), findsOneWidget);
    expect(find.text('${state.me.swapsCompleted}'), findsOneWidget);
    expect(find.text('Skills I Teach'), findsOneWidget);
    expect(find.text('Skills I Want to Learn'), findsOneWidget);

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('the three profile stat cards have the same height', (
    tester,
  ) async {
    await pumpApp(tester, logicalSize: const Size(360, 780));
    await goToTab(tester, 'Profile');
    double heightOf(String label) => tester
        .getSize(
          find
              .ancestor(of: find.text(label), matching: find.byType(Card))
              .first,
        )
        .height;
    final heights = [
      heightOf('Swaps Completed'),
      heightOf('Active Chats'),
      heightOf('Saved'),
    ];
    expect(heights.toSet().length, 1, reason: 'heights differ: $heights');
  });

  testWidgets('the Android back button goes Home before leaving the app', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await goToTab(tester, 'Profile');
    expect(state.tabIndex, 4);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(state.tabIndex, 0);
  });

  testWidgets('no layout overflow on a small 320dp phone in light and dark', (
    tester,
  ) async {
    final state = await pumpApp(tester, logicalSize: const Size(320, 640));
    for (final dark in [false, true]) {
      state.setDark(dark);
      await tester.pumpAndSettle();
      for (final tab in ['Home', 'Explore', 'Post', 'Swaps', 'Profile']) {
        await goToTab(tester, tab);
        expect(tester.takeException(), isNull, reason: '$tab (dark=$dark)');
      }
      // Messages tab and a conversation screen.
      await openMessages(tester);
      await tester.tap(find.text(state.threads.first.peer.name));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'chat (dark=$dark)');
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });
}
