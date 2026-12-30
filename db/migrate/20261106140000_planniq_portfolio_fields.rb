# frozen_string_literal: true

# A portfolio's manager and its next board (OpPortfolioPage), as project attributes people can fill in themselves.
class PlanniqPortfolioFields < ActiveRecord::Migration[7.1]
  def up = OpenProject::Planniq::Attributes.seed!

  def down; end
end
