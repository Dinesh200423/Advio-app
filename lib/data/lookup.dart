import '../domain/entities.dart';

extension MemberLookup on List<Member> {
  Member? byId(String? id) {
    for (final m in this) {
      if (m.id == id) return m;
    }
    return null;
  }

  String? firstName(String? id) => byId(id)?.firstName;
}

extension CustomerLookup on List<Customer> {
  Customer? byId(String? id) {
    for (final c in this) {
      if (c.id == id) return c;
    }
    return null;
  }

  String? nameOf(String? id) => byId(id)?.displayName;
}

extension ProjectLookup on List<Project> {
  Project? byId(String? id) {
    for (final p in this) {
      if (p.id == id) return p;
    }
    return null;
  }
}
