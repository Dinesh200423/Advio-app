import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

/// A plain page of headed paragraphs, used for the terms and the privacy policy.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<(String, String)> sections;

  static const _updated = 'Last updated 27 December 2026';
  static const _contact =
      'ADVIO, Chennai, Tamil Nadu, India. WhatsApp or call +91 89391 27720, or use the form at dinesh200423.github.io/advio-site.';

  // Keep both texts true to what the app does. Check them again when adding online payments,
  // crash reports, analytics or push notifications.
  static const terms = LegalScreen(
    title: 'Terms of service',
    sections: [
      (
        'Agreement',
        'These terms are between you and ADVIO ("we"), which runs this app. By creating an account or using the app you agree to them. If you use it for a business, you confirm you may agree on its behalf.',
      ),
      (
        'What the app does',
        'ADVIO helps freelancers and service businesses keep track of leads, customers, quotations, invoices, tasks, projects and expenses.',
      ),
      (
        'Your account',
        'Give correct details and keep your password private. You must be 18 or older. The owner of a workspace decides who joins and what they can see, and is responsible for how the team uses it.',
      ),
      (
        'Free trial and subscription',
        'A new workspace starts with a 7-day free trial. After that it needs a paid plan. The price is shown on the Subscription page before you pay. If you cancel, the workspace stays open until the end of the period you paid for.',
      ),
      (
        'When a trial or plan ends',
        'The workspace is locked, but your records are kept. It opens again when you choose a plan. You can also ask us for a copy of your records, or ask us to delete them.',
      ),
      (
        'Your records',
        'Your records belong to you. We use them only to run the app for you. You must have the right to store the details you enter about your own customers and team.',
      ),
      (
        'Quotations, invoices and tax',
        'The app does the sums from what you enter. It does not give tax, legal or accounting advice. Check the tax rates, GST details and totals before you send a document, and keep the records the law asks you to keep.',
      ),
      (
        'Messages you send',
        'WhatsApp and email messages are sent by you, from your own apps and accounts. You are responsible for what you send and who you send it to.',
      ),
      (
        'Fair use',
        'Do not use the app for anything illegal, to send spam, to reach other people\u2019s data, or to disturb the service. We may suspend an account that does, and will tell you why where we can.',
      ),
      (
        'Availability and responsibility',
        'We work to keep the app running and your records safe, but cannot promise it will never be interrupted or have faults. As far as the law allows, we are not responsible for indirect losses such as lost profit, and our total responsibility is limited to what you paid us in the last 12 months. Nothing here removes rights the law gives you.',
      ),
      (
        'Changes to these terms',
        'We may update these terms as the app changes. The date at the top shows the latest version. We will tell you in the app or by email before an important change takes effect.',
      ),
      (
        'Law',
        'These terms follow the laws of India. Disputes are handled by the courts in Chennai, Tamil Nadu.',
      ),
      ('Contact', _contact),
    ],
  );

  static const privacy = LegalScreen(
    title: 'Privacy policy',
    sections: [
      (
        'Who we are',
        'ADVIO runs this app and looks after your account details. For the records you keep about your own customers, you decide what is stored and why, and we store it on your behalf.',
      ),
      (
        'What we collect',
        'Your account: name, email, phone if you add it, and a password, which is stored only in scrambled form.\n\nYour business: name, address, contact details, logo, tax number, and the payment details you want printed on invoices.\n\nYour records: leads, customers, quotations, invoices, payments, projects, tasks, expenses, notes and team members.\n\nA change log: who added, changed or deleted a record, what changed, and when.',
      ),
      (
        'What we do not collect',
        'The app does not read your contacts, location, messages or call history. It opens only the pictures and files you choose. It has no advertising and no tracking tools.',
      ),
      (
        'How it is used',
        'To run the app for you and your team, to sign you in, to send account emails and invitations, to show alerts in the app, to help when you contact us, and to manage your subscription. We do not sell your information or use it for advertising.',
      ),
      (
        'Who can see it',
        'People in your workspace, within the role the owner gives them. Staff see only the work assigned to them and the projects and customers it belongs to. Other businesses cannot see your records. We open them only to help you, to fix a fault, or if the law requires it.',
      ),
      (
        'Where it is stored',
        'With Supabase, the company that provides our database and sign-in, on servers in Tokyo, Japan. This means your information is stored outside India. It is encrypted on its way to and from the app.',
      ),
      (
        'Sending by WhatsApp or email',
        'When you send a quotation or invoice, the app opens WhatsApp, your email or another app you choose. What you send is then covered by that company\u2019s own privacy policy.',
      ),
      (
        'How long it is kept',
        'For as long as you have an account, including while a workspace is locked, so that nothing is lost. When you ask us to delete your account we delete your records, including the change log, unless the law requires us to keep something.',
      ),
      (
        'Your rights',
        'You can see and correct most details in the app. You can also ask us for a copy of your information, to correct or delete it, or to stop using it, and you can name someone to act for you. If we do not settle a complaint, you can take it to the Data Protection Board of India.',
      ),
      (
        'If something goes wrong',
        'If your information is exposed in a security incident, we will tell you and the authorities as the law requires.',
      ),
      ('Children', 'The app is for businesses and is not meant for anyone under 18.'),
      (
        'Changes to this policy',
        'The date at the top shows the latest version. We will tell you in the app or by email before an important change takes effect.',
      ),
      ('Contact and complaints', _contact),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: backOrHome(context), title: Text(title)),
      body: PageScroll(
        top: Gap.sm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(_updated, style: Type.small),
            for (final (heading, body) in sections) ...[
              SectionHeader(heading),
              Text(body, style: Type.body),
            ],
          ],
        ),
      ),
    );
  }
}
