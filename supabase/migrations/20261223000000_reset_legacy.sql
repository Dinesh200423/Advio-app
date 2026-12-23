-- Removes the v1.0.3 schema (single-studio tables) so the multi-business schema can replace it.
-- The old data is not carried over: the rebuild starts fresh. Every statement is "if exists", so
-- this is a no-op on a new, empty project.

drop trigger if exists link_team_member on auth.users;

drop table if exists
  public.activity,
  public.automation_rules,
  public.checklist_templates,
  public.project_checklists,
  public.maintenance_plans,
  public.tickets,
  public.notifications,
  public.expenses,
  public.invoices,
  public.quotations,
  public.tasks,
  public.projects,
  public.leads,
  public.clients,
  public.workspace_settings,
  public.team_members
  cascade;

drop function if exists public.link_team_member() cascade;
drop function if exists public.link_login_to_member() cascade;
drop function if exists public.set_updated_at() cascade;
drop function if exists public.submit_enquiry cascade;
drop schema if exists app cascade;
