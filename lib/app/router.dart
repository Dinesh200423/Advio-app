import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/collections.dart';
import '../data/session.dart';
import '../features/team/team_screen.dart';
import '../features/team/member_form_screen.dart';
import '../features/expenses/expenses_screen.dart';
import '../features/import_data/import_screen.dart';
import '../features/catalog/catalog_screen.dart';
import '../features/search/search_screen.dart';
import '../features/expenses/expense_form_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/subscription/locked_screen.dart';
import '../features/subscription/subscription_screen.dart';
import '../features/account/legal_screen.dart';
import '../features/account/profile_screen.dart';
import '../features/alerts/alerts_screen.dart';
import '../features/auth/auth_layout.dart' show LoadingScreen;
import '../features/auth/auth_screens.dart';
import '../features/billing/billing_screen.dart';
import '../features/billing/invoice_detail_screen.dart';
import '../features/billing/invoice_form_screen.dart';
import '../features/billing/payment_form_screen.dart';
import '../features/billing/quotation_detail_screen.dart';
import '../features/billing/quotation_form_screen.dart';
import '../features/customers/customer_detail_screen.dart';
import '../features/customers/customer_form_screen.dart';
import '../features/customers/customers_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/leads/lead_detail_screen.dart';
import '../features/leads/lead_form_screen.dart';
import '../features/leads/leads_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/not_found_screen.dart';
import '../features/shell/pages.dart';
import '../features/work/project_detail_screen.dart';
import '../features/work/project_form_screen.dart';
import '../features/work/task_detail_screen.dart';
import '../features/work/task_form_screen.dart';
import '../features/work/work_screen.dart';

/// A closed workspace still lets the owner reach the plan screen, and anyone sign out.
const _openWhenLocked = {'/locked', '/subscription', '/more'};

const _signedOutPaths = {'/login', '/register', '/forgot'};

/// Readable at every stage, including before signing up.
const _alwaysOpen = {'/terms', '/privacy'};

/// Sends people to the screen that matches how far they are into signing up.
String? _guard(Stage stage, bool locked, String path) {
  if (_alwaysOpen.contains(path)) return null;
  switch (stage) {
    case Stage.loading:
      return path == '/loading' ? null : '/loading';
    case Stage.newPassword:
      return path == '/new-password' ? null : '/new-password';
    case Stage.signedOut:
      return _signedOutPaths.contains(path) ? null : '/login';
    case Stage.verifying:
      return path == '/verify' ? null : '/verify';
    case Stage.onboarding:
      return path == '/onboarding' ? null : '/onboarding';
    case Stage.ready:
      final isEntry =
          _signedOutPaths.contains(path) ||
          path == '/verify' ||
          path == '/onboarding' ||
          path == '/loading';
      if (isEntry) return '/';
      if (locked) return _openWhenLocked.contains(path) ? null : '/locked';
      return path == '/locked' ? '/' : null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier<(Stage, bool)>((
    ref.read(sessionProvider).stage,
    ref.read(lockedProvider),
  ));
  ref.listen(sessionProvider, (_, next) => changes.value = (next.stage, changes.value.$2));
  ref.listen(lockedProvider, (_, locked) => changes.value = (changes.value.$1, locked));
  ref.onDispose(changes.dispose);

  // On the web the address follows every page, so it can be refreshed, bookmarked and shared.
  // Every pushed page has its own route here, so each address can be opened directly.
  GoRouter.optionURLReflectsImperativeAPIs = true;

  // The page asked for at launch, kept while the saved login is checked.
  String? wanted;

  Future<String?> openWanted(String target) async {
    final loaded = await workspaceLoaded(ref);
    wanted = null;
    return loaded ? target : '/';
  }

  FutureOr<String?> redirect(BuildContext context, GoRouterState state) {
    final (stage, locked) = changes.value;
    final path = state.uri.path;
    if (stage == Stage.loading) {
      final known = state.fullPath?.isNotEmpty ?? false;
      if (known && path != '/' && path != '/loading') wanted = state.uri.toString();
    } else if (stage != Stage.ready) {
      wanted = null;
    } else if (wanted case final target? when path == '/loading') {
      return openWanted(target);
    }
    return _guard(stage, locked, path);
  }

  Page<void> page(Widget child) => NoTransitionPage(child: child);

  return GoRouter(
    refreshListenable: changes,
    errorBuilder: (_, _) => const NotFoundScreen(),
    redirect: redirect,
    routes: [
      GoRoute(path: '/loading', builder: (_, _) => const LoadingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (_, _) => const ForgotScreen()),
      GoRoute(path: '/new-password', builder: (_, _) => const NewPasswordScreen()),
      GoRoute(path: '/locked', builder: (_, _) => const LockedScreen()),
      GoRoute(path: '/verify', builder: (_, _) => const VerifyScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: (_, _) => page(const DashboardScreen()),
                routes: [GoRoute(path: 'search', builder: (_, _) => const SearchScreen())],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leads',
                pageBuilder: (_, _) => page(const LeadsScreen()),
                routes: [
                  GoRoute(path: 'new', builder: (_, _) => const LeadFormScreen()),
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => LeadDetailScreen(leadId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => LeadFormScreen(leadId: s.pathParameters['id']),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customers',
                pageBuilder: (_, _) => page(const CustomersScreen()),
                routes: [
                  GoRoute(path: 'new', builder: (_, _) => const CustomerFormScreen()),
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => CustomerDetailScreen(customerId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => CustomerFormScreen(customerId: s.pathParameters['id']),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/work',
                pageBuilder: (_, state) => page(
                  WorkScreen(
                    key: ValueKey(state.uri.queryParameters['view']),
                    showProjects: state.uri.queryParameters['view'] == 'projects',
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'tasks/new',
                    builder: (_, s) => TaskFormScreen(
                      projectId: s.uri.queryParameters['projectId'],
                      customerId: s.uri.queryParameters['customerId'],
                    ),
                  ),
                  GoRoute(
                    path: 'tasks/:id',
                    builder: (_, s) => TaskDetailScreen(taskId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => TaskFormScreen(taskId: s.pathParameters['id']),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'projects/new',
                    builder: (_, s) =>
                        ProjectFormScreen(customerId: s.uri.queryParameters['customerId']),
                  ),
                  GoRoute(
                    path: 'projects/:id',
                    builder: (_, s) => ProjectDetailScreen(projectId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => ProjectFormScreen(projectId: s.pathParameters['id']),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/billing',
                pageBuilder: (_, state) => page(
                  BillingScreen(
                    key: ValueKey(state.uri.queryParameters['view']),
                    showInvoices: state.uri.queryParameters['view'] == 'invoices',
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'quotations/new',
                    builder: (_, s) =>
                        QuotationFormScreen(customerId: s.uri.queryParameters['customerId']),
                  ),
                  GoRoute(
                    path: 'invoices/new',
                    builder: (_, s) => InvoiceFormScreen(
                      quotationId: s.uri.queryParameters['quotationId'],
                      customerId: s.uri.queryParameters['customerId'],
                    ),
                  ),
                  GoRoute(
                    path: 'invoices/:id',
                    builder: (_, s) => InvoiceDetailScreen(invoiceId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => InvoiceFormScreen(invoiceId: s.pathParameters['id']),
                      ),
                      GoRoute(
                        path: 'payment',
                        builder: (_, s) => PaymentFormScreen(invoiceId: s.pathParameters['id']!),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'quotations/:id',
                    builder: (_, s) => QuotationDetailScreen(quotationId: s.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => QuotationFormScreen(quotationId: s.pathParameters['id']),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/terms', builder: (_, _) => LegalScreen.terms),
      GoRoute(path: '/privacy', builder: (_, _) => LegalScreen.privacy),
      GoRoute(path: '/notifications', builder: (_, _) => const AlertsScreen()),
      GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
      GoRoute(
        path: '/team',
        builder: (_, _) => const TeamScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const MemberFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, s) => MemberFormScreen(memberId: s.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/expenses',
        builder: (_, _) => const ExpensesScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const ExpenseFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, s) => ExpenseFormScreen(expenseId: s.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/catalog',
        builder: (_, _) => const CatalogScreen(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const CatalogFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, s) => CatalogFormScreen(itemId: s.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(path: '/import', builder: (_, _) => const ImportScreen()),
      GoRoute(path: '/subscription', builder: (_, _) => const SubscriptionScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    ],
  );
});
