import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tokens.dart';
import '../../data/collections.dart';
import '../../domain/permissions.dart';
import '../../ui/widgets.dart';
import 'search_logic.dart';

/// One box that finds leads, customers, quotations, invoices, projects and tasks.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _box = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentMemberProvider).role;
    final hits = searchEverything(
      _query,
      leads: ref.watch(visibleLeadsProvider),
      customers: ref.watch(customersProvider),
      quotations: ref.watch(quotationsProvider),
      invoices: ref.watch(invoicesProvider),
      projects: ref.watch(projectsProvider),
      tasks: ref.watch(visibleTasksProvider),
      canSeeMoney: role.canSeeMoney,
    );
    HitKind? last;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _box,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search people, bills, projects, tasks',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _box.clear();
                      setState(() => _query = '');
                    },
                  ),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            Gap.page,
            Gap.sm,
            Gap.page,
            MediaQuery.paddingOf(context).bottom + Gap.lg,
          ),
          children: [
            Frame(
              child: _query.trim().length < 2
                  ? const EmptyNote(
                      title: 'Find anything',
                      body: 'Type a name, phone number, email, invoice number or the words in a task.',
                    )
                  : hits.isEmpty
                  ? EmptyNote(
                      title: 'No matches',
                      body:
                          'Nothing matches "${_query.trim()}". Check the spelling, or try fewer words.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final h in hits) ...[
                          if (h.kind != last) SectionHeader((last = h.kind).label),
                          RuledRow(
                            title: h.title,
                            subtitle: h.subtitle.isEmpty ? null : h.subtitle,
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push(h.route),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
