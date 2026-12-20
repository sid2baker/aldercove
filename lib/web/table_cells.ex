defmodule Aldercove.Web.TableCells do
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext

  def scan_name(value), do: Aldercove.Secrets.open(value, "scan-name")
  def file_size(bytes), do: "#{ceil(bytes / 1024)} KiB"

  def case_status(plan) do
    alias Aldercove.Medication.Plan
    rows = Plan.items(plan)

    cond do
      is_binary(plan.patient) -> gettext("Patient assigned")
      rows == [] -> gettext("Selecting")
      Plan.ready?(rows) -> gettext("Reviewed")
      Enum.any?(rows, &(&1["decision"] == "unclear")) -> gettext("Unclear")
      true -> gettext("In review")
    end
  end

  def email(value), do: Aldercove.Secrets.open(value, "email")
  def actor(%{operation: :document_received, actor_id: nil}), do: gettext("Scanner")
  def actor(%{actor_id: nil}), do: gettext("Local operator")
  def actor(event), do: reference(event.labels.actor || gettext("Account"), event.actor_id)

  def subject(event) do
    fallback =
      case event.labels.kind do
        :medication -> gettext("Medication plan")
        :document -> gettext("Document")
        :role -> gettext("Role")
        :organization -> gettext("Organization")
        :account -> gettext("Account")
      end

    reference(event.labels.subject || fallback, event.subject_id)
  end

  defp reference(label, id) do
    assigns = %{label: label, id: id}

    ~H"""
    <details class="activity-reference">
      <summary>{@label}</summary>
      <code>{@id}</code>
    </details>
    """
  end

  def can_manage?(user, %{current_user: actor}, permission) do
    user.kind != :owner and user.id != actor.id and permission in actor.grants
  end

  def label(:document_received), do: gettext("Document received")
  def label("medication.review"), do: gettext("Review medication plans")
  def label(:plan_changed), do: gettext("Medication plan updated")
  def label(:plan_assigned), do: gettext("Patient assignment confirmed")
  def label(:review_saved), do: gettext("Scan review saved")
  def label(:credentials_changed), do: gettext("Credentials changed")
  def label(:owner), do: gettext("Owner")
  def label(:admin), do: gettext("Administrator")
  def label(:member), do: gettext("Member")
  def label(:pending), do: gettext("Pending")
  def label(:active), do: gettext("Active")
  def label(:disabled), do: gettext("Disabled")
  def label("users.view"), do: gettext("View accounts")
  def label("users.invite"), do: gettext("Invite members")
  def label("users.revoke"), do: gettext("Revoke invitations")
  def label("users.disable"), do: gettext("Disable accounts")
  def label("users.reset"), do: gettext("Issue recovery codes")
  def label("roles.view"), do: gettext("View roles")
  def label("roles.manage"), do: gettext("Manage roles")
  def label("roles.assign"), do: gettext("Assign roles")
  def label("audit.view"), do: gettext("View activity")
  def label("scans.delete"), do: gettext("Delete scans")
  def label("medication.delete"), do: gettext("Delete medication cases")
  def label(:scan_deleted), do: gettext("Scan deleted")
  def label(:case_deleted), do: gettext("Medication case deleted")
  def label("scans.view"), do: gettext("Review scans")
  def label(:setup), do: gettext("Setup started")
  def label(:reset), do: gettext("Owner reset requested")
  def label(:activated), do: gettext("Account activated")
  def label(:recovered), do: gettext("Password reset")
  def label(:invite), do: gettext("Invitation issued")
  def label(:renew), do: gettext("Invitation renewed")
  def label(:recover), do: gettext("Recovery requested")
  def label(:revoke), do: gettext("Invitation revoked")
  def label(:disable), do: gettext("Account disabled")
  def label(:enable), do: gettext("Account enabled")
  def label(:assign), do: gettext("Roles assigned")
  def label(:define_role), do: gettext("Role created")
  def label(:rename), do: gettext("Organization renamed")
end
