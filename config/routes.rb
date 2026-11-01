# frozen_string_literal: true

Rails.application.routes.draw do
  # The first page of New project (change portfolio-levels-and-hierarchy).
  get "planniq/projects/new", to: "planniq/new_projects#new", as: :planniq_new_project
  post "planniq/projects/new", to: "planniq/new_projects#create"
end
