# frozen_string_literal: true

Rails.application.routes.draw do
  # The first page of New project (change portfolio-levels-and-hierarchy).
  get "projects/start", to: "planniq/new_projects#new", as: :planniq_new_project
  post "projects/start", to: "planniq/new_projects#create"
  # The Projects list as CSV, with the columns planniq's list shows (change projects-list).
  # The global Work items list as CSV (change work-items).
  get "exports/work_items", to: "planniq/work_item_exports#show", as: :planniq_work_items_export, defaults: { format: :csv }
  # The actions of the product backlog and the notes of a sprint (change boards-backlogs-teams).
  scope "projects/:project_id", as: :planniq do
    post "members/:user_id/resend", to: "planniq/member_invites#resend", as: :member_resend
    post "backlog_items/move", to: "planniq/backlog_items#move", as: :backlog_items_move
    # The state of a work package on the stage board of classic work (10 November 2026).
    post "stage_board/:id", to: "planniq/stage_board#update", as: :stage_board_item
    post "backlog_items/:id/top", to: "planniq/backlog_items#top", as: :backlog_item_top
    post "backlog_items/:id/ready", to: "planniq/backlog_items#ready", as: :backlog_item_ready
    post "backlog_items/:id/split", to: "planniq/backlog_items#split", as: :backlog_item_split
    patch "sprint_notes/:sprint_id", to: "planniq/sprint_notes#update", as: :sprint_note
    # The stages of an Agifall project and their tolerances (ADR 0025).
    get "stages", to: "planniq/stages#index", as: :stages
    patch "stages/tolerances/:id", to: "planniq/stages#update_tolerance", as: :stage_tolerance
    post "stages/checkpoints", to: "planniq/stages#add_checkpoint", as: :stage_checkpoints
    post "stages", to: "planniq/stages#create"
    patch "stages/:id", to: "planniq/stages#update", as: :stage
    delete "stages/:id", to: "planniq/stages#destroy"
    post "stages/:id/close", to: "planniq/stages#close", as: :stage_close
    post "stages/:id/reopen", to: "planniq/stages#reopen", as: :stage_reopen
    # PI planning of a train (change trains-and-pi).
    get "pi", to: "planniq/pi#index", as: :pi
    post "pi/vote", to: "planniq/pi#vote", as: :pi_vote
    # The rules a train switches on (9 November 2026).
    post "train_rules", to: "planniq/train_rules#update", as: :train_rules
    post "pi/changes", to: "planniq/pi#create_change", as: :pi_changes
    post "pi/changes/:id/approve", to: "planniq/pi#approve", as: :pi_change_approve
    post "pi/changes/:id/decline", to: "planniq/pi#decline", as: :pi_change_decline
  end
  # The delivering side agrees to a dependency (9 November 2026, ADR 0039).
  post "dependencies/:id/agree", to: "planniq/dependencies#agree", as: :planniq_dependency_agree
  # A person's Home (change home).
  put "home/layout", to: "planniq/home#layout", as: :planniq_home_layout
  put "widget_sizes", to: "planniq/widget_sizes#update"
  # A simulation server (ADR 0041); elsewhere these answer 404.
  get "simulations", to: "planniq/simulations#index", as: :planniq_simulations
  post "simulations", to: "planniq/simulations#create"
  get "simulations/:id", to: "planniq/simulations#show", as: :planniq_simulation
  delete "simulations/:id", to: "planniq/simulations#destroy"
  post "simulations/:id/advance", to: "planniq/simulations#advance", as: :planniq_simulation_advance
  post "simulations/:id/choose", to: "planniq/simulations#choose", as: :planniq_simulation_choose
  get "projects/:project_id/critical_path", to: "planniq/roadmaps#critical_path"
  patch "finances/reports/:report", to: "planniq/money#report_setting", as: :planniq_report_setting
  post "home/widgets", to: "planniq/home#add", as: :planniq_home_widgets
  post "home/reset", to: "planniq/home#reset", as: :planniq_home_reset
  post "home/mood", to: "planniq/home#mood", as: :planniq_home_mood
  post "home/text", to: "planniq/home#text", as: :planniq_home_text
  post "home/quick", to: "planniq/home#quick", as: :planniq_home_quick
  post "home/quick/:id/done", to: "planniq/home#quick_done", as: :planniq_home_quick_done
  post "home/quick/:id/undo", to: "planniq/home#quick_undo", as: :planniq_home_quick_undo
  post "home/quick/:id/move", to: "planniq/home#quick_move", as: :planniq_home_quick_move
  # A person's widgets on a project's Overview (OpProjectOverview).
  put "projects/:project_id/overview_widgets/layout", to: "planniq/project_widgets#layout", as: :planniq_project_widgets_layout
  post "projects/:project_id/overview_widgets", to: "planniq/project_widgets#add", as: :planniq_project_widgets
  # The Text widget: a person's own text about the project (16 November 2026, design-system ADR 0039).
  post "projects/:project_id/overview_widgets/text", to: "planniq/project_widgets#text", as: :planniq_project_widgets_text
  # The global Timelines page and its what-if scenarios (change timelines).
  get "timelines", to: "planniq/timelines#index", as: :planniq_timelines
  post "timelines/scenarios", to: "planniq/timelines#create_scenario", as: :planniq_timeline_scenarios
  delete "timelines/scenarios/:id", to: "planniq/timelines#destroy_scenario", as: :planniq_timeline_scenario
  post "timelines/scenarios/:id/apply", to: "planniq/timelines#apply_scenario", as: :planniq_timeline_scenario_apply
  # Planniq's Portfolios page (change portfolios); OpenProject's own list stays at /portfolios.
  get "portfolios", to: "planniq/portfolios#index", as: :planniq_portfolios
  # Decisions, Intake and a project's logs (change decisions-intake).
  get "decisions", to: "planniq/decisions#index", as: :planniq_decisions
  get "decisions/:id", to: "planniq/decisions#show", as: :planniq_decision
  post "decisions/:id/decide", to: "planniq/decisions#decide", as: :planniq_decide
  post "requests/:project_id/decide", to: "planniq/decisions#decide_request", as: :planniq_decide_request
  get "intake", to: "planniq/decisions#intake", as: :planniq_intake
  post "intake/:id/score", to: "planniq/decisions#score", as: :planniq_intake_score
  post "intake/:id/move", to: "planniq/decisions#move", as: :planniq_intake_move
  get "projects/:project_id/logs", to: "planniq/decisions#logs", as: :planniq_logs
  get "projects/:project_id/roadmaps", to: "planniq/roadmaps#show", as: :planniq_roadmaps
  post "reports/:id/save_as", to: "planniq/reports#save_as", as: :planniq_dashboard_save_as
  post "reports/:id/share", to: "planniq/reports#share", as: :planniq_dashboard_share
  post "reports/:id/save", to: "planniq/reports#save", as: :planniq_dashboard_save
  post "reports/:id/star", to: "planniq/reports#star", as: :planniq_dashboard_star
  post "project_views", to: "planniq/project_views#create", as: :planniq_project_views
  delete "project_views/:index", to: "planniq/project_views#destroy", as: :planniq_project_view
  # Reports and their dashboards (change reports).
  # Onboarding: the tour's moves and the checklist's Ways of working (change onboarding).
  post "onboarding/tour", to: "planniq/onboarding#tour", as: :planniq_onboarding_tour
  get "onboarding/ways", to: "planniq/onboarding#ways", as: :planniq_onboarding_ways

  # Administration: standard roles and work item types (change administration).
  get "admin/role_overview", to: "planniq/admin#roles", as: :planniq_admin_roles
  post "admin/role_overview/:id/copy", to: "planniq/admin#copy_role", as: :planniq_admin_copy_role
  get "admin/type_overview", to: "planniq/admin#types", as: :planniq_admin_types
  post "admin/type_overview", to: "planniq/admin#create_type"
  patch "admin/type_overview/:id", to: "planniq/admin#update_type", as: :planniq_admin_type
  delete "admin/type_overview/:id", to: "planniq/admin#destroy_type"

  # People (change people-and-account).
  get "people", to: "planniq/people#index", as: :planniq_people
  get "people/export", to: "planniq/people_exports#show", as: :planniq_people_export, defaults: { format: :csv }

  # Delivery (change delivery): pages, and the API a Forgejo pipeline calls with the delivery token.
  get "delivery", to: "planniq/delivery#index", as: :planniq_delivery
  get "projects/:project_id/delivery", to: "planniq/delivery#show", as: :planniq_project_delivery
  patch "projects/:project_id/delivery/repo", to: "planniq/delivery#link_repo", as: :planniq_delivery_repo
  post "projects/:project_id/delivery/cases", to: "planniq/delivery#add_case", as: :planniq_test_cases
  post "projects/:project_id/delivery/runs", to: "planniq/delivery#start_run", as: :planniq_test_runs
  post "projects/:project_id/delivery/pipeline", to: "planniq/delivery#run_pipeline", as: :planniq_run_pipeline
  post "projects/:project_id/delivery/plans", to: "planniq/delivery#create_plan", as: :planniq_test_plans
  delete "projects/:project_id/delivery/plans/:id", to: "planniq/delivery#destroy_plan", as: :planniq_test_plan
  post "projects/:project_id/delivery/runs/:run_id/cases/:case_id", to: "planniq/delivery#record", as: :planniq_test_result
  get "development/:id", to: "planniq/delivery#development", as: :planniq_development
  post "development/:id/start_work", to: "planniq/delivery#start_work", as: :planniq_start_work
  post "delivery_api/deploys", to: "planniq/pipeline#create_deploy"
  get "delivery_api/deploys/:id", to: "planniq/pipeline#show_deploy"
  post "delivery_api/test_results", to: "planniq/pipeline#create_results"
  post "delivery_api/packages", to: "planniq/pipeline#create_package"

  # The service desk and its portal (change service-desk).
  get "service_desk", to: "planniq/service_desk#index", as: :planniq_service_desk
  post "service_desk/:id/assign", to: "planniq/service_desk#assign", as: :planniq_desk_assign
  post "service_desk/:id/link", to: "planniq/service_desk#link", as: :planniq_desk_link
  post "service_desk/:id/intake", to: "planniq/service_desk#intake", as: :planniq_desk_intake
  get "portal", to: "planniq/service_desk#portal", as: :planniq_portal
  post "portal", to: "planniq/service_desk#file"

  # Create work item, the dialog under the green + (ADR 0039).
  get "new_work_item/options", to: "planniq/new_work_items#options", as: :planniq_new_work_item_options
  post "new_work_item", to: "planniq/new_work_items#create", as: :planniq_new_work_item

  # A work item by its key (ADR 0035).
  get "item_keys/lookup", to: "planniq/item_keys#lookup"
  get "item_keys/:id", to: "planniq/item_keys#show"
  get "items/:key", to: "planniq/item_keys#open"

  # One notification read; the list is core's address (OpNotifications).
  post "notifications/:id/read", to: "planniq/notifications#read", as: :planniq_notification_read

  # Workflows (change workflows).
  get "flows", to: "planniq/workflows#index", as: :planniq_workflows
  post "flows", to: "planniq/workflows#create"
  patch "flows/connectors", to: "planniq/workflows#connectors", as: :planniq_workflow_connectors
  patch "flows/:id", to: "planniq/workflows#update", as: :planniq_workflow
  delete "flows/:id", to: "planniq/workflows#destroy"
  post "flows/:id/steps", to: "planniq/workflows#add_step", as: :planniq_workflow_steps
  patch "flows/:id/steps", to: "planniq/workflows#update_step"
  delete "flows/:id/steps", to: "planniq/workflows#remove_step"
  get "flows/:id/runs", to: "planniq/workflows#runs", as: :planniq_workflow_runs

  get "reports", to: "planniq/reports#index", as: :planniq_reports
  post "reports", to: "planniq/reports#create"
  put "reports/:id/layout", to: "planniq/reports#layout", as: :planniq_dashboard_layout
  post "reports/:id/widgets", to: "planniq/reports#add", as: :planniq_dashboard_widgets
  delete "reports/:id", to: "planniq/reports#destroy", as: :planniq_dashboard
  # The global Wiki page and Share minutes (change meetings-wiki-news).
  get "wiki", to: "planniq/collaborate#wiki", as: :planniq_wiki
  post "meetings/:id/share_minutes", to: "planniq/collaborate#share_minutes", as: :planniq_share_minutes
  # Resource management (change resources).
  get "resources", to: "planniq/resources#index", as: :planniq_resources
  post "resources/allocate", to: "planniq/resources#allocate", as: :planniq_resources_allocate
  get "availability", to: "planniq/resources#availability", as: :planniq_availability
  post "availability/move", to: "planniq/resources#move_hours", as: :planniq_move_hours
  patch "availability", to: "planniq/resources#update_availability"
  post "availability/time_off", to: "planniq/resources#add_time_off", as: :planniq_time_offs
  delete "availability/time_off/:id", to: "planniq/resources#remove_time_off", as: :planniq_time_off
  # Money and time (change money-and-time).
  get "finances", to: "planniq/money#finances", as: :planniq_finances
  # Boards built and saved on the global Boards page (10 November 2026, ADR 0039).
  post "saved_boards", to: "planniq/saved_boards#create", as: :planniq_saved_boards
  patch "saved_boards/:id", to: "planniq/saved_boards#update", as: :planniq_saved_board
  delete "saved_boards/:id", to: "planniq/saved_boards#destroy"
  # Sharing a saved board (11 November 2026): who, and the link (a flat page, or a way in for contributors).
  patch "saved_boards/:id/share", to: "planniq/saved_boards#share", as: :planniq_saved_board_share
  get "shared_boards/:token", to: "planniq/shared_boards#show", as: :planniq_shared_board
  # A default board shared with people as it is now (12 November 2026).
  post "board_shares", to: "planniq/board_shares#create", as: :planniq_board_shares
  post "finance_dashboards", to: "planniq/finance_dashboards#create", as: :planniq_finance_dashboards
  patch "finance_dashboards/:id", to: "planniq/finance_dashboards#update", as: :planniq_finance_dashboard
  delete "finance_dashboards/:id", to: "planniq/finance_dashboards#destroy"
  post "finances/contracts", to: "planniq/money#add_contract", as: :planniq_contracts
  post "finances/invoices", to: "planniq/money#add_invoice", as: :planniq_invoices
  post "finances/invoices/:id/paid", to: "planniq/money#invoice_paid", as: :planniq_invoice_paid
  post "finances/commitments", to: "planniq/money#add_commitment", as: :planniq_commitments
  post "finances/commitments/:id/invoiced", to: "planniq/money#commitment_invoiced", as: :planniq_commitment_invoiced
  get "projects/:project_id/money", to: "planniq/money#show", as: :planniq_money
  post "projects/:project_id/money/log", to: "planniq/money#log", as: :planniq_money_log
  post "projects/:project_id/money/submit", to: "planniq/money#submit_week", as: :planniq_money_submit
  post "projects/:project_id/money/decide/:id", to: "planniq/money#decide_week", as: :planniq_money_decide
  get "projects/:project_id/lean_budget", to: "planniq/money#lean", as: :planniq_lean_budget
  patch "projects/:project_id/lean_budget", to: "planniq/money#update_lean"
  # Strategic goals (change goals).
  get "goals", to: "planniq/goals#index", as: :planniq_goals
  get "goals/:id", to: "planniq/goals#show", as: :planniq_goal
  post "goals/:id/check_ins", to: "planniq/goals#check_in", as: :planniq_goal_check_ins
  post "key_results/:id/measure", to: "planniq/goals#measure", as: :planniq_key_result_measure
  # Value streams as label views (change value-streams).
  get "exports/projects", to: "planniq/project_exports#show", as: :planniq_projects_export, defaults: { format: :csv }

  # Addresses from before the name left them: old links and bookmarks still arrive.
  old = ->(rest) { { "workflows" => "flows", "admin/roles" => "admin/role_overview", "admin/types" => "admin/type_overview", "projects/new" => "projects/start" }.fetch(rest, rest) }
  get "planniq/*rest", format: false, to: redirect { |params, request| ["/#{old.call(params[:rest])}", request.query_string.presence].compact.join("?") }
  get "projects/:project_id/planniq/*rest", format: false, to: redirect { |params, request| ["/projects/#{params[:project_id]}/#{params[:rest]}", request.query_string.presence].compact.join("?") }
  get "work_packages/:id/planniq/development", to: redirect("/development/%{id}")
end
