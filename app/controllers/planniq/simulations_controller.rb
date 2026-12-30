# frozen_string_literal: true

module Planniq
  # The simulations of a simulation server: the library, a person's cockpit and result, what each method covers, and the
  # trainer's view of everyone. On any other OpenProject these addresses do not exist.
  class SimulationsController < ::ApplicationController
    TABS = %w[library coverage trainer].freeze

    before_action :require_server
    before_action :require_login
    before_action :find_own_run, only: %i[advance choose destroy]
    no_authorization_required! :index, :show, :create, :advance, :choose, :destroy
    menu_item :planniq_simulations
    helper ::Planniq::ProjectsHelper
    helper ::Planniq::AgileHelper

    def index
      @trainer = trainer?
      @tab = TABS.include?(params[:tab].to_s) ? params[:tab].to_s : "library"
      return deny_access if @tab == "trainer" && !@trainer

      @scenarios = simulation.scenarios
      @runs = SimRun.where(user: User.current).order(updated_at: :desc).to_a
      @coverage = simulation.coverage(@scenarios) if @tab == "coverage"
      @overview = OpenProject::Planniq::SimulationRuns.overview if @tab == "trainer"
      render layout: "base"
    end

    def show
      @run = SimRun.find(params[:id])
      return deny_access unless @run.user_id == User.current.id || trainer?

      @scenario = @run.scenario_data
      @own = @run.user_id == User.current.id
      @waiting = simulation.waiting(@scenario, @run.day, @run.choices)
      @upcoming = simulation.upcoming(@scenario, @run.day)
      @score = simulation.score(@scenario, @run.results, @run.choices)
      render layout: "base"
    end

    def create
      scenario = simulation.scenario(params[:scenario])
      return render_404 unless scenario

      run = OpenProject::Planniq::SimulationRuns.start!(scenario, User.current)
      redirect_to planniq_simulation_path(run), status: :see_other
    end

    def advance
      days = simulation::STEPS.include?(params[:days].to_i) ? params[:days].to_i : 1
      flash[:error] = t("planniq.simulations.answer_first") unless OpenProject::Planniq::SimulationRuns.advance!(@run, days)
      redirect_to planniq_simulation_path(@run), status: :see_other
    end

    def choose
      OpenProject::Planniq::SimulationRuns.choose!(@run, params[:event], params[:choice])
      redirect_to planniq_simulation_path(@run), status: :see_other
    end

    def destroy
      OpenProject::Planniq::SimulationRuns.stop!(@run)
      redirect_to planniq_simulations_path, status: :see_other
    end

    private

    def simulation = OpenProject::Planniq::Simulation

    def require_server = (render_404 unless simulation.server?)

    def trainer? = User.current.admin? || User.current.allowed_globally?(:view_simulation_runs)

    def find_own_run
      @run = SimRun.where(user: User.current).find(params[:id])
    end
  end
end
