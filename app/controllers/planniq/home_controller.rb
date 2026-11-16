# frozen_string_literal: true

module Planniq
  # What a person changes on their Home (change home): order and sizes from the widget grid, widgets added from Add
  # widget, Simple mode on and off, and back to the start of their role. Only their own layout.
  class HomeController < ::ApplicationController
    before_action :require_login
    no_authorization_required! :layout, :add, :reset, :mood, :text, :quick, :quick_done, :quick_undo, :quick_move

    def layout
      record = HomeLayout.for(User.current)
      record.layout = OpenProject::Planniq::Home.normalise(params.permit(layout: %i[key size title tail]).to_h.fetch("layout", []))
      record.save!
      head :no_content
    end

    def add
      record = HomeLayout.for(User.current)
      current = record.layout.presence || OpenProject::Planniq::HomePage.layout_for(User.current)[:layout]
      keys = Array(params[:keys]).map(&:to_s)
      # mode=set (9 November 2026): a click on a card puts its widget on the page or takes it off; Close keeps exactly
      # the ticked widgets, in their place, and adds the new ones under all the others (16 November 2026).
      current = OpenProject::Planniq::Home.normalise(current).select { |w| keys.include?(w["key"]) } if params[:mode] == "set"
      record.layout = OpenProject::Planniq::Home.add(current, keys)
      record.simple = false
      record.save!
      redirect_to home_path
    end

    # How are we feeling today? One mood a day, which can change that day. Answers the widget's body for the page's
    # script, or goes back to Home.
    def mood
      pick = params[:mood].to_s
      if Mood::MOODS.include?(pick)
        record = Mood.find_or_initialize_by(user_id: User.current.id, day: Date.today)
        record.update!(mood: pick)
      end
      return redirect_to(home_path) unless request.xhr?

      render partial: "planniq/home/widgets/mood", locals: { d: OpenProject::Planniq::HomePage.data(User.current, ["mood"])["mood"] }
    end

    # The welcome widget's title and text are each person's own (9 November 2026); empty, or Use the administrator's
    # text, brings the administrator's welcome back.
    def text
      record = HomeLayout.for(User.current)
      if params[:reset].present?
        record.text_title = nil
        record.text_body = nil
      else
        record.text_title = params[:title].to_s.strip.presence&.first(200)
        record.text_body = params[:body].to_s.strip.presence&.first(20_000)
      end
      record.save!
      redirect_to home_path(anchor: "planniq-widget-welcome")
    end

    # Quick tasks (10 November 2026): one line becomes a Task in your simple project, with you as author and
    # assignee; done closes it; move takes it to another project of yours, where it is a work item like any other.
    # Answers the widget's body for the page's script, or goes back to Home.
    def quick
      home = OpenProject::Planniq::HomePage.quick_projects(User.current).find { |p| p.id.to_s == params[:project_id].to_s } ||
             OpenProject::Planniq::HomePage.quick_projects(User.current).first
      subject = params[:subject].to_s.strip.first(255)
      if home && subject.present?
        type = quick_type(home)
        result = ::WorkPackages::CreateService.new(user: User.current)
                                              .call(project: home, type:, subject:, assigned_to: User.current)
        flash_quick(result.success? ? t("planniq.home.quick.added", project: home.name) : result.errors.full_messages.to_sentence)
      end
      quick_answer
    end

    def quick_done
      wp = quick_item(:edit_work_packages)
      closed = ::Status.where(is_closed: true).order(:position).to_a
      status = closed.find { |s| s.name == "Closed" } || closed.find { |s| wp && wp.new_statuses_allowed_to(User.current).include?(s) } || closed.first
      if wp && status
        before = wp.status_id
        result = ::WorkPackages::UpdateService.new(user: User.current, model: wp).call(status:)
        flash_quick(result.success? ? t("planniq.home.quick.done", subject: wp.subject) : result.errors.full_messages.to_sentence)
        @quick_undo = { id: wp.id, status: before } if result.success?
      end
      quick_answer
    end

    # Undo after done (10 November 2026): the task opens again, in the status it had.
    def quick_undo
      wp = quick_item(:edit_work_packages)
      status = ::Status.find_by(id: params[:status]) if params[:status].present?
      status = ::Status.default if status.nil? || status.is_closed?
      if wp && status
        result = ::WorkPackages::UpdateService.new(user: User.current, model: wp).call(status:)
        flash_quick(result.success? ? t("planniq.home.quick.undone", subject: wp.subject) : result.errors.full_messages.to_sentence)
      end
      quick_answer
    end

    def quick_move
      wp = quick_item(:move_work_packages)
      target = ::Project.active.find_by(id: params[:to])
      if wp && target && User.current.allowed_in_project?(:add_work_packages, target)
        type = quick_type(target, wp.type)
        result = ::WorkPackages::UpdateService.new(user: User.current, model: wp).call(project: target, type:)
        flash_quick(result.success? ? t("planniq.home.quick.moved", project: target.name) : result.errors.full_messages.to_sentence)
      end
      quick_answer
    end

    def reset
      HomeLayout.where(user_id: User.current.id).delete_all
      WidgetSize.where(user_id: User.current.id, page: home_path).delete_all
      redirect_to home_path
    end

    private

    # A work item of one of your simple projects that you may change this way.
    def quick_item(permission)
      wp = ::WorkPackage.visible(User.current).find_by(id: params[:id])
      return unless wp && OpenProject::Planniq::Attributes.simple?(wp.project)

      wp if User.current.allowed_in_project?(permission, wp.project) || User.current.allowed_in_project?(:edit_work_packages, wp.project)
    end

    def flash_quick(text) = (@quick_said = text)

    # The type a quick task gets in a project: the one it has when the project has it, else Task, else the first.
    def quick_type(project, keep = nil)
      ids = ::Project.reflect_on_association(:project_types).klass.where(project_id: project.id).pluck(:type_id)
      return keep if keep && ids.include?(keep.id)

      types = ::Type.where(id: ids).order(:position)
      types.find_by(name: "Task") || types.first || ::Type.order(:position).first
    end

    def quick_answer
      return redirect_to(home_path(anchor: "planniq-widget-quick_tasks"), notice: @quick_said) unless request.xhr?

      render partial: "planniq/home/widgets/quick_tasks",
             locals: { d: OpenProject::Planniq::HomePage.data(User.current, ["quick_tasks"])["quick_tasks"], said: @quick_said, undo: @quick_undo }
    end
  end
end
