import 'package:material_ui/material_ui.dart';

import '../app/tokens.dart';
import '../domain/enums.dart';

/// One place that decides which colour each status wears, so a status looks the same everywhere.
Color leadStageColor(LeadStage s) => switch (s) {
  LeadStage.won => Palette.moss,
  LeadStage.lost => Palette.clay,
  LeadStage.proposal || LeadStage.negotiation => Palette.slate,
  LeadStage.followUp => Palette.amber,
  _ => Palette.graphite,
};

Color quotationStatusColor(QuotationStatus s) => switch (s) {
  QuotationStatus.accepted => Palette.moss,
  QuotationStatus.rejected || QuotationStatus.expired => Palette.clay,
  QuotationStatus.sent => Palette.slate,
  QuotationStatus.draft => Palette.graphite,
};

Color invoiceStatusColor(InvoiceStatus s) => switch (s) {
  InvoiceStatus.paid => Palette.moss,
  InvoiceStatus.overdue => Palette.clay,
  InvoiceStatus.partiallyPaid => Palette.amber,
  InvoiceStatus.issued => Palette.slate,
  InvoiceStatus.draft || InvoiceStatus.cancelled => Palette.graphite,
};

Color projectStatusColor(ProjectStatus s) => switch (s) {
  ProjectStatus.completed => Palette.moss,
  ProjectStatus.active => Palette.slate,
  ProjectStatus.onHold => Palette.amber,
  ProjectStatus.planned => Palette.graphite,
};

Color taskStatusColor(TaskStatus s) => switch (s) {
  TaskStatus.completed => Palette.moss,
  TaskStatus.inProgress => Palette.slate,
  TaskStatus.todo => Palette.graphite,
};
