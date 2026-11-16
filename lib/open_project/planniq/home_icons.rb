# frozen_string_literal: true

module OpenProject
  module Planniq
    # The glyph of each home widget in the Add widget dialog, as OpHome's picker draws it: the inside of a 24 px
    # stroke icon. Written from the board; plain data.
    module HomeIcons
      ICONS = {
        # Delivery (16 November 2026, design-system ADR 0039)
        "delivery_overview" => '<path d="M16 18l6-6-6-6M8 6l-6 6 6 6"></path>',
        "delivery_teams" => '<path d="M3 3h7v18H3zM14 3h7v10h-7z"></path>',
        "delivery_releases" => '<path d="M4.5 16.5c-1.5 1.26-2 5-2 5s3.74-.5 5-2c.71-.84.7-2.13-.09-2.91a2.18 2.18 0 0 0-2.91-.09zM12 15l-3-3a22 22 0 0 1 2-3.95A12.88 12.88 0 0 1 22 2c0 2.72-.78 7.5-6 11a22.35 22.35 0 0 1-4 2zM9 12H4s.55-3.03 2-4c1.62-1.08 5 0 5 0M12 15v5s3.03-.55 4-2c1.08-1.62 0-5 0-5"></path>',
        "delivery_prs" => '<path d="M18 21a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM6 9a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM13 6h3a2 2 0 0 1 2 2v7M6 9v12"></path>',
        "delivery_pipelines" => '<path d="M23 6l-9.5 9.5-5-5L1 18M17 6h6v6"></path>',
        "delivery_tests" => '<path d="M22 11.08V12a10 10 0 1 1-5.93-9.14M22 4L12 14.01l-3-3"></path>',
        # The Meetings calendar and Text (16 November 2026, design-system ADR 0039)
        "meetings_calendar" => '<path d="M4 6h16v15H4zM4 10h16M8 3v4M16 3v4M8 14h3v3H8z"></path>',
        "custom_text" => '<path d="M4 7V4h16v3M9 20h6M12 4v16"></path>',
        "project_health" => '<path d="M12 22V11M12 11c0-4 3-7 7-7 0 4-3 7-7 7zM12 14c0-3-2.5-5.5-6-5.5 0 3.5 2.5 5.5 6 5.5zM7 22h10"></path>',
        "project_hours" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 6v6l4 2"></path>',
        "assigned" => '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"></path>',
        "due_week" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 6v6l4 2"></path>',
        "work_table" => '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"></path>',
        "status_per_project" => '<path d="M3 3v18h18M7 16V9M12 16V5M17 16v-4"></path>',
        "overdue" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 8v4M12 16h.01"></path>',
        "mentions" => '<path d="M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM16 8v5a3 3 0 0 0 6 0v-1a10 10 0 1 0-3.92 7.94"></path>',
        "hierarchy" => '<path d="M4 4h6v4H4zM10 6h4v12h4M14 12h4M18 10h3v4h-3zM18 16h3v4h-3z"></path>',
        "dependencies" => '<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"></path>',
        "strategic_goals" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 18a6 6 0 1 0 0-12 6 6 0 0 0 0 12zM12 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"></path>',
        "portfolio_backlog" => '<path d="M4 4h6v4H4zM10 6h4v12h4M14 12h4M18 10h3v4h-3zM18 16h3v4h-3z"></path>',
        "portfolio_kanban" => '<path d="M3 3h18v18H3zM9 3v18M15 3v18"></path>',
        "lean_budget" => '<path d="M4 10h12M4 14h9M19 6a7.7 7.7 0 0 0-5.2-2A7.9 7.9 0 0 0 6 12c0 4.4 3.5 8 7.8 8 2 0 3.8-.8 5.2-2"></path>',
        "guardrails" => '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path>',
        "flow_metrics" => '<path d="M3 3v18h18M7 14l4-4 3 3 6-6"></path>',
        "epics" => '<path d="M12 2 2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5"></path>',
        "pi_objectives" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 18a6 6 0 1 0 0-12 6 6 0 0 0 0 12zM12 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"></path>',
        "pi_features" => '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"></path>',
        "train_teams" => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"></path>',
        "pi_roadmap" => '<path d="M3 6h10M7 12h12M5 18h8"></path>',
        "pi_planner" => '<path d="M19 4H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zM16 2v4M8 2v4M3 10h18"></path>',
        "current_sprint" => '<path d="M12 2 2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5"></path>',
        "burndown" => '<path d="M3 3v18h18M7 14l4-4 3 3 6-6"></path>',
        "velocity" => '<path d="M3 3v18h18M7 16V9M12 16V5M17 16v-4"></path>',
        "team_backlog" => '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"></path>',
        "team_members" => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"></path>',
        "phases" => '<path d="M12 2 22 12 12 22 2 12z"></path>',
        "stages" => '<path d="M12 2 22 12 12 22 2 12z"></path>',
        "earned_value" => '<path d="M3 3v18h18M7 14l4-4 3 3 6-6"></path>',
        "tolerances" => '<path d="M12 14l4-4M3.34 19a10 10 0 1 1 17.32 0"></path>',
        "work_packages" => '<path d="M3 3h18v18H3zM9 3v18M15 3v18"></path>',
        "project_board" => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"></path>',
        "risks" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 8v4M12 16h.01"></path>',
        "projects" => '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"></path>',
        "project_status" => '<path d="M12 14l4-4M3.34 19a10 10 0 1 1 17.32 0"></path>',
        "project_requests" => '<path d="M22 12h-6l-2 3h-4l-2-3H2M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z"></path>',
        "milestones" => '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1zM4 22v-7"></path>',
        "members" => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"></path>',
        "board" => '<path d="M3 3h18v18H3zM9 3v18M15 3v18"></path>',
        "roadmap" => '<path d="M3 6h10M7 12h12M5 18h8"></path>',
        "timelines" => '<path d="M3 6h10M7 12h12M5 18h8"></path>',
        "team_capacity" => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"></path>',
        "sprint_backlog" => '<path d="M12 2 2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5"></path>',
        "calendar" => '<path d="M19 4H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zM16 2v4M8 2v4M3 10h18"></path>',
        "today_tomorrow" => '<path d="M19 4H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zM16 2v4M8 2v4M3 10h18"></path>',
        "time_week" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 6v6l4 2"></path>',
        "quick_tasks" => '<path d="M12 5v14M5 12h14"></path>',
        "log_time" => '<path d="M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 8v8M8 12h8"></path>',
        "budget_per_project" => '<path d="M4 10h12M4 14h9M19 6a7.7 7.7 0 0 0-5.2-2A7.9 7.9 0 0 0 6 12c0 4.4 3.5 8 7.8 8 2 0 3.8-.8 5.2-2"></path>',
        "news" => '<path d="M4 22h16a2 2 0 0 0 2-2V4a2 2 0 0 0-2-2H8a2 2 0 0 0-2 2v16a2 2 0 0 1-2 2zm0 0a2 2 0 0 1-2-2v-9c0-1.1.9-2 2-2h2M18 14h-8M15 18h-5M10 6h8v4h-8z"></path>',
        "meetings" => '<path d="M23 7l-7 5 7 5V7zM14 5H3a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h11a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2z"></path>',
        "wiki_page" => '<path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20V2H6.5A2.5 2.5 0 0 0 4 4.5v15zM4 19.5A2.5 2.5 0 0 0 6.5 22H20v-5"></path>',
        "activity" => '<path d="M22 12h-4l-3 9L9 3l-3 9H2"></path>',
        "welcome" => '<path d="M17 10H3M21 6H3M21 14H3M17 18H3"></path>',
        "mood" => '<circle cx="12" cy="12" r="10"></circle><path d="M8 14s1.5 2 4 2 4-2 4-2M9 9h.01M15 9h.01"></path>',
        "files" => '<path d="M14.5 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7.5L14.5 2zM14 2v6h6"></path>',
        "mail" => '<path d="M4 4h16c1.1 0 2 .9 2 2v12c0 1.1-.9 2-2 2H4c-1.1 0-2-.9-2-2V6c0-1.1.9-2 2-2zM22 6l-10 7L2 6"></path>',
        "ways_of_working" => '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"></path>',
        "directorates" => '<path d="M4 4h6v4H4zM10 6h4v12h4M14 12h4M18 10h3v4h-3zM18 16h3v4h-3z"></path>'
      }.freeze

      def self.[](key) = ICONS.fetch(key.to_s, ICONS["assigned"])
    end
  end
end
