import 'enums.dart';

/// What each role is allowed to do. The backend will enforce the same rules; the app uses them to hide what a person cannot use.
extension RolePermissions on Role {
  /// Staff only work with the leads, tasks and projects assigned to them.
  bool get seesEverything => this != Role.staff;

  bool get canManageTeam => this == Role.owner || this == Role.admin;
  bool get canEditSettings => this == Role.owner || this == Role.admin;
  bool get canSeeMoney => this != Role.staff;
  bool get canSeeReports => this != Role.staff;
  bool get canManageSubscription => this == Role.owner;

  /// The roles this role may give to someone else. Nobody can hand out a role above their own.
  List<Role> get canAssign => switch (this) {
    Role.owner => [Role.admin, Role.manager, Role.staff],
    Role.admin => [Role.manager, Role.staff],
    _ => const [],
  };

  /// Whether this role may change or deactivate a person who holds [other].
  bool canManage(Role other) => canAssign.contains(other);
}
