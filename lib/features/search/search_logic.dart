import '../../domain/entities.dart';

enum HitKind { lead, customer, quotation, invoice, project, task }

extension HitKindLabel on HitKind {
  String get label => switch (this) {
    HitKind.lead => 'Leads',
    HitKind.customer => 'Customers',
    HitKind.quotation => 'Quotations',
    HitKind.invoice => 'Invoices',
    HitKind.project => 'Projects',
    HitKind.task => 'Tasks',
  };
}

/// One thing the search found, with where to open it.
class SearchHit {
  const SearchHit(this.kind, this.id, this.title, this.subtitle, this.route, this.score);
  final HitKind kind;
  final String id;
  final String title;
  final String subtitle;
  final String route;

  /// Lower is a better match.
  final int score;
}

String _fold(String s) => s.toLowerCase().trim();

/// Digits only, so "98840 22110" finds "+91 98840-22110".
String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// How well [fields] match every word in [query]: null if any word is missing, else a score where
/// lower is better (a word at the start of the main field beats one buried in a note).
int? _match(String query, List<String> fields) {
  final words = _fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return null;
  final haystack = fields.map(_fold).toList();
  final digitsHay = fields.map(_digits).toList();
  var score = 0;
  for (final w in words) {
    final wd = _digits(w);
    var best = 99;
    for (var i = 0; i < haystack.length; i++) {
      final at = haystack[i].indexOf(w);
      if (at >= 0) {
        final atWordStart = at == 0 || !RegExp(r'[a-z0-9]').hasMatch(haystack[i][at - 1]);
        best = [
          best,
          (i == 0 ? 0 : 10) + (atWordStart ? 0 : 5) + (at == 0 ? 0 : 1),
        ].reduce((a, b) => a < b ? a : b);
      } else if (wd.length >= 3 && digitsHay[i].contains(wd)) {
        best = best < 12 ? best : 12;
      }
    }
    if (best == 99) return null;
    score += best;
  }
  return score;
}

/// Looks for [query] across everything the person is allowed to see. Money documents are searched
/// only when [canSeeMoney]. Results are best match first, at most [limit] per kind.
List<SearchHit> searchEverything(
  String query, {
  required List<Lead> leads,
  required List<Customer> customers,
  required List<Quotation> quotations,
  required List<Invoice> invoices,
  required List<Project> projects,
  required List<Task> tasks,
  required bool canSeeMoney,
  int limit = 8,
}) {
  if (query.trim().length < 2) return const [];
  final customerName = {for (final c in customers) c.id: c.displayName};
  final hits = <SearchHit>[];

  void add(SearchHit? h) {
    if (h != null) hits.add(h);
  }

  for (final l in leads) {
    final s = _match(query, [l.name, l.company, l.phone, l.email, l.notes]);
    if (s != null) {
      add(
        SearchHit(
          HitKind.lead,
          l.id,
          l.name,
          l.company.isEmpty ? l.source.label : l.company,
          '/leads/${l.id}',
          s,
        ),
      );
    }
  }
  for (final c in customers) {
    final s = _match(query, [c.displayName, c.name, c.phone, c.email, c.taxId, c.address, c.notes]);
    if (s != null) {
      add(
        SearchHit(
          HitKind.customer,
          c.id,
          c.displayName,
          c.company.isEmpty ? c.phone : c.name,
          '/customers/${c.id}',
          s,
        ),
      );
    }
  }
  if (canSeeMoney) {
    for (final q in quotations) {
      final s = _match(query, [
        q.number,
        customerName[q.customerId] ?? '',
        ...q.items.map((i) => i.description),
      ]);
      if (s != null) {
        add(
          SearchHit(
            HitKind.quotation,
            q.id,
            q.number,
            customerName[q.customerId] ?? '',
            '/billing/quotations/${q.id}',
            s,
          ),
        );
      }
    }
    for (final i in invoices) {
      final s = _match(query, [
        i.number,
        customerName[i.customerId] ?? '',
        ...i.items.map((x) => x.description),
      ]);
      if (s != null) {
        add(
          SearchHit(
            HitKind.invoice,
            i.id,
            i.number,
            customerName[i.customerId] ?? '',
            '/billing/invoices/${i.id}',
            s,
          ),
        );
      }
    }
  }
  for (final p in projects) {
    final s = _match(query, [p.name, customerName[p.customerId] ?? '', p.description]);
    if (s != null) {
      add(
        SearchHit(
          HitKind.project,
          p.id,
          p.name,
          customerName[p.customerId] ?? '',
          '/work/projects/${p.id}',
          s,
        ),
      );
    }
  }
  for (final t in tasks) {
    final s = _match(query, [t.title, t.description]);
    if (s != null) {
      add(
        SearchHit(
          HitKind.task,
          t.id,
          t.title,
          customerName[t.customerId] ?? '',
          '/work/tasks/${t.id}',
          s,
        ),
      );
    }
  }

  // Keep the best few of each kind, grouped in a fixed order.
  final out = <SearchHit>[];
  for (final kind in HitKind.values) {
    final mine = hits.where((h) => h.kind == kind).toList()
      ..sort(
        (a, b) => a.score != b.score ? a.score.compareTo(b.score) : a.title.compareTo(b.title),
      );
    out.addAll(mine.take(limit));
  }
  return out;
}
