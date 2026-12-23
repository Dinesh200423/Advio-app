import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelance_os/data/backend/backend.dart';
import 'package:freelance_os/data/collections.dart';
import 'package:freelance_os/data/session.dart';
import 'package:freelance_os/data/sync_errors.dart';
import 'package:freelance_os/domain/entities.dart';
import 'package:freelance_os/domain/enums.dart';

import 'support/fake_backend.dart';

/// Lets queued microtasks and zero-delay futures run.
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<ProviderContainer> signedIn(FakeBackend backend) async {
  final c = ProviderContainer(overrides: [backendProvider.overrideWithValue(backend)]);
  addTearDown(c.dispose);
  c.read(sessionProvider);
  await settle();
  // Keep the collections alive, as screens would.
  for (final p in [leadsProvider, membersProvider, quotationsProvider, notificationsProvider]) {
    c.listen(p, (_, _) {});
  }
  c.listen(businessProvider, (_, _) {});
  c.listen(subscriptionProvider, (_, _) {});
  await settle();
  return c;
}

void main() {
  test('a saved login goes straight into the business, as that member', () async {
    final c = await signedIn(signedInOwner());
    final s = c.read(sessionProvider);
    expect(s.stage, Stage.ready);
    expect(s.businessId, 'biz-1');
    expect(c.read(currentMemberProvider).id, 'm-owner');
    expect(c.read(currentMemberProvider).role, Role.owner);
    expect(c.read(businessProvider).name, 'Asha Photography');
    expect(c.read(subscriptionProvider).state, SubscriptionState.trialing);
  });

  test('a login with no business is sent to set one up', () async {
    final b = FakeBackend(
      user: const AuthUser(id: 'user-9', email: 'new@example.com', confirmed: true),
    );
    final c = await signedIn(b);
    expect(c.read(sessionProvider).stage, Stage.onboarding);
  });

  test('an unconfirmed login waits on the email', () async {
    final b = FakeBackend(
      user: const AuthUser(id: 'user-9', email: 'new@example.com', confirmed: false),
    );
    final c = await signedIn(b);
    expect(c.read(sessionProvider).stage, Stage.verifying);
  });

  test('signing in with the wrong password keeps people out and says why', () async {
    final b = signedInOwner()..user = null;
    final c = await signedIn(b);
    expect(c.read(sessionProvider).stage, Stage.signedOut);
    await expectLater(
      c.read(sessionProvider.notifier).signIn('asha@example.com', 'nope'),
      throwsA(isA<BackendFailure>()),
    );
    await c.read(sessionProvider.notifier).signIn('asha@example.com', 'right-password');
    expect(c.read(sessionProvider).stage, Stage.ready);
  });

  test('registering, confirming and setting up creates the business on the server', () async {
    final b = FakeBackend();
    b.rpcResults['create_business'] = (p) {
      b.table('businesses').add({'id': 'biz-new', 'name': p['business_name']});
      b.table('members').add({
        'id': 'm-new',
        'business_id': 'biz-new',
        'user_id': 'user-1',
        'name': 'Asha Nair',
        'email': 'asha@example.com',
        'role': 'owner',
        'active': true,
      });
      return 'biz-new';
    };
    final c = await signedIn(b);
    final session = c.read(sessionProvider.notifier);
    await session.register(
      name: 'Asha Nair',
      email: 'asha@example.com',
      password: 'right-password',
    );
    expect(c.read(sessionProvider).stage, Stage.verifying);

    await session.confirmEmail();
    expect(c.read(sessionProvider).stage, Stage.onboarding);

    await session.finishOnboarding(
      const Business(name: 'Asha Photography', type: 'Photography studio', timezone: 'Asia/Dubai'),
    );
    expect(c.read(sessionProvider).stage, Stage.ready);
    expect(c.read(sessionProvider).businessId, 'biz-new');
    expect(b.calls, contains('rpc:create_business'));
    expect(b.table('businesses').first['timezone'], 'Asia/Dubai');
  });

  test('records load from the server, and new ones are saved and numbered there', () async {
    final b = signedInOwner();
    b.table('customers').add({
      'id': 'c1',
      'business_id': 'biz-1',
      'name': 'Ravi',
      'created_at': '2026-12-21T10:00:00Z',
    });
    final c = await signedIn(b);
    c.listen(customersProvider, (_, _) {});
    await settle();
    expect(c.read(customersProvider).single.name, 'Ravi');

    final q = Quotation(
      id: 'q-local',
      number: 'QT-draft',
      customerId: 'c1',
      date: DateTime(2026, 12, 23),
      validUntil: DateTime(2027, 1, 6),
      items: const [LineItem(description: 'Shoot', quantity: 1, rate: 20000)],
    );
    c.read(quotationsProvider.notifier).add(q);
    expect(c.read(quotationsProvider).single.number, 'QT-draft', reason: 'shown at once');
    await settle();
    expect(c.read(quotationsProvider).single.number, 'QT-0001', reason: 'server number');
    expect(b.table('quotations').single['business_id'], 'biz-1');
  });

  test('a refused change is rolled back and the reason is reported', () async {
    final b = signedInOwner()..refuse.add('leads');
    final c = await signedIn(b);
    c
        .read(leadsProvider.notifier)
        .add(
          Lead(
            id: 'l1',
            name: 'Kite',
            source: LeadSource.website,
            createdAt: DateTime(2026, 12, 23),
          ),
        );
    expect(c.read(leadsProvider), hasLength(1));
    await settle();
    expect(c.read(leadsProvider), isEmpty);
    expect(c.read(syncErrorsProvider)?.message, 'You do not have permission to do that.');
  });

  test('changes made elsewhere arrive through live updates', () async {
    final b = signedInOwner();
    final c = await signedIn(b);
    b.table('leads').add({
      'id': 'l9',
      'business_id': 'biz-1',
      'name': 'From the web',
      'source': 'website',
      'stage': 'newLead',
      'created_at': '2026-12-23T09:00:00Z',
    });
    b.touch('leads');
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await settle();
    expect(c.read(leadsProvider).single.name, 'From the web');
  });

  test('notes go to the timeline table, conversion uses the server', () async {
    final b = signedInOwner();
    b.table('leads').add({
      'id': 'l1',
      'business_id': 'biz-1',
      'name': 'Kite',
      'source': 'referral',
      'stage': 'proposal',
      'created_at': '2026-12-22T09:00:00Z',
    });
    b.rpcResults['convert_lead'] = (p) {
      b.table('leads').first.addAll({'stage': 'won', 'customer_id': 'c-new'});
      b.table('customers').add({
        'id': 'c-new',
        'business_id': 'biz-1',
        'name': 'Kite',
        'created_at': '2026-12-23T09:00:00Z',
      });
      return 'c-new';
    };
    final c = await signedIn(b);
    c.listen(customersProvider, (_, _) {});
    await settle();

    c.read(leadsProvider.notifier).logNote('l1', 'Called, keen', 'm-owner');
    expect(c.read(leadsProvider).single.history.first.text, 'Called, keen');
    await settle();
    expect(b.table('activities').single['body'], 'Called, keen');
    expect(b.table('activities').single['lead_id'], 'l1');

    final id = await c
        .read(leadsProvider.notifier)
        .convert(c.read(leadsProvider).single, 'm-owner');
    expect(id, 'c-new');
    expect(c.read(leadsProvider).single.stage, LeadStage.won);
    expect(c.read(customersProvider).single.id, 'c-new');
  });

  test('alerts come from the server: the app never creates them for a real account', () async {
    final b = signedInOwner();
    b.table('notifications').add({
      'id': 'n1',
      'member_id': 'm-owner',
      'title': 'Task due today',
      'body': 'Edit photos',
      'at': '2026-12-23T08:00:00Z',
      'read': false,
    });
    final c = await signedIn(b);
    c.read(notificationsProvider.notifier).send(userIds: ['m-owner'], title: 'Local', body: '');
    expect(c.read(notificationsProvider).map((n) => n.title), ['Task due today']);

    c.read(notificationsProvider.notifier).markAllRead('m-owner');
    await settle();
    expect(b.table('notifications').single['read'], true);
    expect(c.read(unreadAlertsProvider), 0);
  });

  test('adding a person goes through the invitation function', () async {
    final b = signedInOwner();
    b.rpcResults['invite-member'] = (body) {
      b.table('members').add({
        'id': 'm2',
        'business_id': 'biz-1',
        'name': body['name'],
        'email': body['email'],
        'role': body['role'],
        'active': true,
        'created_at': '2026-12-23T10:00:00Z',
      });
      return {'memberId': 'm2', 'invite': 'sent'};
    };
    final c = await signedIn(b);
    await c
        .read(membersProvider.notifier)
        .invite(name: 'Priya', email: 'priya@example.com', phone: '', role: Role.staff);
    expect(b.calls, contains('invoke:invite-member:priya@example.com'));
    expect(c.read(membersProvider).map((m) => m.name), containsAll(['Asha Nair', 'Priya']));
  });

  test('plans cannot be switched on from the app for a real account yet', () async {
    final c = await signedIn(signedInOwner());
    final sub = c.read(subscriptionProvider.notifier);
    expect(sub.canPayInApp, isFalse);
    sub.subscribe();
    expect(c.read(subscriptionProvider).state, SubscriptionState.trialing);
  });

  test('signing out clears the session and the records', () async {
    final b = signedInOwner();
    b.table('leads').add({
      'id': 'l1',
      'business_id': 'biz-1',
      'name': 'Kite',
      'created_at': '2026-12-22T09:00:00Z',
    });
    final c = await signedIn(b);
    expect(c.read(leadsProvider), hasLength(1));
    await c.read(sessionProvider.notifier).signOut();
    await settle();
    expect(c.read(sessionProvider).stage, Stage.signedOut);
    expect(c.read(leadsProvider), isEmpty);
    expect(b.calls, contains('signOut'));
  });

  test('a password-reset link asks for a new password, then goes in', () async {
    final b = signedInOwner();
    final c = await signedIn(b);
    b.recovery.add(null);
    await settle();
    expect(c.read(sessionProvider).stage, Stage.newPassword);
    await c.read(sessionProvider.notifier).setNewPassword('a-new-password');
    expect(b.calls, contains('updatePassword'));
    expect(c.read(sessionProvider).stage, Stage.ready);
  });
}
