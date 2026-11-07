# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/life_cycle"

# Phases run in the order of their dates, also when a stage shares its definition with another way's phase.
class LifeCycleOrderTest < Minitest::Test
  Definition = Struct.new(:position, :name)
  Phase = Struct.new(:name, :start_date, :definition)

  def test_phases_order_by_their_start
    closing = Phase.new("Closing", Date.new(2026, 8, 18), Definition.new(4))
    design = Phase.new("Design", Date.new(2026, 1, 11), Definition.new(7))
    undated = Phase.new("Test", nil, Definition.new(9))
    ordered = [closing, undated, design].sort_by { |p| OpenProject::Planniq::LifeCycle.order_key(p) }
    assert_equal %w[Design Closing Test], ordered.map(&:name)
  end

  def test_phases_without_dates_run_in_the_order_of_their_way
    stages = { "Closing" => 4, "Initiation" => 7, "Design" => 8, "Build" => 9, "Test" => 10 }
    phases = stages.map { |name, position| Phase.new(name, nil, Definition.new(position, name)) }
    ordered = phases.sort_by { |p| OpenProject::Planniq::LifeCycle.order_key(p) }
    assert_equal %w[Initiation Design Build Test Closing], ordered.map(&:name)
  end

  def test_the_phases_of_pm2_keep_their_order
    names = %w[Closing Executing Initiating Planning]
    phases = names.each_with_index.map { |name, i| Phase.new(name, nil, Definition.new(i, name)) }
    ordered = phases.sort_by { |p| OpenProject::Planniq::LifeCycle.order_key(p) }
    assert_equal %w[Initiating Planning Executing Closing], ordered.map(&:name)
  end
end
