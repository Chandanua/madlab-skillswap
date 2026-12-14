// Post a skill: validated form that prepends a new card to the Home feed.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/skill_card.dart';

class PostScreen extends StatefulWidget {
  const PostScreen({super.key});

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _teach = TextEditingController();
  final _learn = TextEditingController();
  final _area = TextEditingController();
  final _about = TextEditingController();
  String? _category;
  bool _areaPrefilled = false;
  // Bumped after each submit so the dropdown is rebuilt with no selection.
  int _formVersion = 0;
  // After a failed submit the fields re-check themselves as the user types,
  // so each error message disappears as soon as that field is fixed.
  bool _submitAttempted = false;

  @override
  void dispose() {
    _teach.dispose();
    _learn.dispose();
    _area.dispose();
    _about.dispose();
    super.dispose();
  }

  void _submit(AppState state) {
    if (!_formKey.currentState!.validate()) {
      setState(() => _submitAttempted = true);
      return;
    }
    final skill = _teach.text.trim();
    state.addPost(
      skill: skill,
      category: _category!,
      wants: _learn.text.trim(),
      area: _area.text.trim(),
      description: _about.text.trim(),
    );
    // Reset the form for next time.
    _teach.clear();
    _learn.clear();
    _about.clear();
    _area.text = state.me.area;
    setState(() {
      _category = null;
      _formVersion++;
      _submitAttempted = false;
    });
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text('"$skill" is now live on your feed!')),
      );
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? 'Please enter $label' : null;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    if (!_areaPrefilled) {
      _area.text = state.me.area; // sensible default from the profile
      _areaPrefilled = true;
    }

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Form(
        key: _formKey,
        autovalidateMode: _submitAttempted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Post a skill',
              style: weighted(text.headlineSmall, FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Tell your neighbourhood what you can teach and what you want to learn.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            TextFormField(
              controller: _teach,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Skill I can teach',
                hintText: 'e.g. Flutter app development',
                prefixIcon: Icon(Icons.school_outlined),
              ),
              validator: (v) => _required(v, 'a skill you can teach'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey('category-$_formVersion'),
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                for (final c in state.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v),
              validator: (v) => v == null ? 'Please pick a category' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _learn,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Skill I want to learn',
                hintText: 'e.g. Acoustic guitar',
                prefixIcon: Icon(Icons.lightbulb_outline_rounded),
              ),
              validator: (v) => _required(v, 'a skill you want to learn'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _area,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Area / Location',
                hintText: 'e.g. Koramangala',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
              validator: (v) => _required(v, 'your area'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _about,
              maxLines: 3,
              maxLength: 160,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Short description (optional)',
                alignLabelWithHint: true,
                prefixIcon: Padding(
                  padding: EdgeInsets.only(bottom: 44),
                  child: Icon(Icons.notes_rounded),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: () => _submit(state),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Post to feed'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
