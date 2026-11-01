# frozen_string_literal: true

Rails.application.routes.draw do
  # The first page of New project (change portfolio-levels-and-hierarchy).
  get "planniq/projects/new", to: "planniq/new_projects#new", as: :planniq_new_project
  post "planniq/projects/new", to: "planniq/new_projects#create"
  # The Projects list as CSV, with the columns planniq's list shows (change projects-list).
  # The global Work items list as CSV (change work-items).
  get "planniq/work_items/export", to: "planniq/work_item_exports#show", as: :planniq_work_items_export, defaults: { format: :csv }
  get "planniq/projects/export", to: "planniq/project_exports#show", as: :planniq_projects_export, defaults: { format: :csv }
end
