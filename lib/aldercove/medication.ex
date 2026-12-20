defmodule Aldercove.Medication do
  use Ash.Domain, otp_app: :aldercove, extensions: [AshJido]
  alias Aldercove.Medication.Plan

  jido do
    expose(:extract_page)
  end

  resources do
    resource Aldercove.Medication.PageView do
      define :page_views, action: :for_plan, args: [:plan_id]
      define :remember_page, action: :remember, args: [:plan_id, :page, :view]
    end

    resource Plan do
      define :begin_extraction, args: [:pages, :language]
      define :finish_page, args: [:rows]
      define :control_extraction, args: [:command]
      define :cancel_extraction
      define :extract_page, action: :extract_page, args: [:id, :version]
      define :checkpoint, args: [:rows]
      define :learn_name, args: [:name]
      define :get_plan, action: :read, get_by: [:id]
      define :open_files, args: [:images]
      define :save_selection, args: [:items]
      define :review, args: [:index, :fields, :decision]
      define :assign_patient, args: [:name, :birth, :confirmed]
      define :recent
    end
  end
end
