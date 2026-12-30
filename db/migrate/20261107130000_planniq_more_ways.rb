# frozen_string_literal: true

# PRINCE2, PMBOK and PMflex as ways of working of their own (ADR 0041): the attribute Way of working gets their options.
class PlanniqMoreWays < ActiveRecord::Migration[7.1]
  def up
    OpenProject::Planniq::Attributes.seed!
  end

  def down; end
end
