import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../ui/widgets.dart';

/// A plain page of headed paragraphs, used for the terms and the privacy policy.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<(String, String)> sections;

  static const terms = LegalScreen(
    title: 'Terms of service',
    sections: [
      (
        'Using ADVIO',
        'ADVIO is a business management app for freelancers and service businesses. You may use it to manage your own leads, customers, quotations, invoices, tasks and expenses.',
      ),
      (
        'Your account',
        'You are responsible for the people you add to your workspace and for keeping sign-in details private. The owner of a workspace controls who can see what.',
      ),
      (
        'Free trial and subscription',
        'A new workspace starts with a 7-day free trial. After that a monthly subscription keeps it open. If a trial or plan ends, the workspace is locked but your data is kept.',
      ),
      (
        'Your data',
        'Your records belong to you. You can export them, and you can ask for them to be deleted when you close your account.',
      ),
    ],
  );

  static const privacy = LegalScreen(
    title: 'Privacy policy',
    sections: [
      (
        'What we collect',
        'The details you enter: your name and email, your business details, and the leads, customers, invoices and other records you create.',
      ),
      (
        'How it is used',
        'To run the app for you and your team, to send alerts you have asked for, and to bill your subscription. Your business data is not sold or used for advertising.',
      ),
      (
        'Who can see it',
        'Only the people in your workspace, within the roles you give them. Staff see only the work assigned to them.',
      ),
      (
        'Your choices',
        'You can correct your details in the app, and you can ask for your data to be exported or deleted.',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
          child: Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Text(
                    'Draft wording. It must be reviewed and replaced with your final legal text before the app is released.',
                    style: Type.small.copyWith(color: Palette.clay),
                  ),
                ),
                for (final (heading, body) in sections) ...[
                  SectionHeader(heading),
                  Text(body, style: Type.body),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
