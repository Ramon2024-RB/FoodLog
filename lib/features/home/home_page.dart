import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../backup/backup_page.dart';
import '../cooking/cook_suggestions_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _openCookingSuggestions(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CookSuggestionsPage(),
      ),
    );
  }

  void _openBackup(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BackupPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        Text(
          'FoodLog',
          style: Theme.of(context)
              .textTheme
              .headlineLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text('Deine Küche. Dein Essen. Dein Plan.'),
        const SizedBox(height: 28),
        Text('Was essen wir heute?', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        Card(
          color: colors.primaryContainer,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openCookingSuggestions(context),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.ramen_dining_outlined, size: 42, color: colors.onPrimaryContainer),
                  const SizedBox(height: 14),
                  Text(
                    'Kochen mit deinem Vorrat',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.onPrimaryContainer,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Entdecke, welche deiner Rezepte du bereits kochen kannst und welche Zutaten noch fehlen.',
                    style: TextStyle(color: colors.onPrimaryContainer),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _openCookingSuggestions(context),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Was kann ich heute kochen?'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Text('Schnellzugriff', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Meine Rezepte'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/recipes'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.kitchen_outlined),
            title: const Text('Mein Vorrat'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/pantry'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.shopping_cart_outlined),
            title: const Text('Einkaufsliste'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/shopping'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.save_alt_outlined),
            title: const Text('Datensicherung'),
            subtitle: const Text('Backup erstellen oder einspielen'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openBackup(context),
          ),
        ),
      ],
    );
  }
}
