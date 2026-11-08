# frozen_string_literal: true

require "test_helper"
require "open_project/planniq/admin"

# Administration (change administration): standard roles, copies, the grouped dropdown and the types.
class AdminTest < Minitest::Test
  A = OpenProject::Planniq::Admin

  def test_twenty_four_standard_roles_in_five_groups
    assert_equal 24, A.standard_names.length
    assert_equal 5, A::ROLES.length
    assert_equal "program", A.group_of("Release train engineer")
    assert A.standard?("Reader")
    refute A.standard?("Release train engineer (custom)")
  end

  def test_every_role_names_known_permissions_and_more_for_managers
    A::ROLES.values.flatten(1).each { |name, _, keys| assert_empty keys - A::ALL, name }
    assert_operator A::MANAGER.length, :>, A::TEAM.length
    assert_equal %i[manage_members], A.op_permissions(%w[manage_members plan_pi], %w[manage_members view_project])
  end

  def test_copy_a_role
    assert_equal "Release train engineer (custom)", A.copy_name("Release train engineer", [])
    assert_equal "Release train engineer (custom 2)", A.copy_name("Release train engineer", ["Release train engineer (custom)"])
  end

  def test_roles_grouped_for_the_dropdown
    out = A.grouped(["Developer", "Reader", "Project manager", "Mine"])
    assert_equal %w[project team other custom], out.map(&:first)
    assert_equal ["Mine"], out.last.last
  end

  def test_eighteen_types_in_five_groups
    # Work package is no type (8 November 2026): its work is a Deliverable.
    assert_equal 18, A.type_count
    assert_equal %w[strategy agile every classic logs], A::TYPES.keys
  end
end
