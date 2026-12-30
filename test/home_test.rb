# frozen_string_literal: true

require "test_helper"
require "date"
require "open_project/planniq/home"
require "open_project/planniq/delivery_widgets"
require "open_project/planniq/home_icons"
require "open_project/planniq/home_widgets"
require "open_project/planniq/home_page"
require "yaml"

# Home as a personal grid of widgets (change home): role starts, Simple mode and the rules of a stored layout.
class HomeTest < Minitest::Test
  H = OpenProject::Planniq::Home

  def test_every_start_names_known_widgets
    H::ROLE_STARTS.each_value { |keys| keys.each { |key| assert H::WIDGETS.key?(key), key } }
  end

  def test_the_role_decides_the_start
    assert_equal :product_owner, H.role_key(["Member", "Product owner"])
    assert_equal :program_manager, H.role_key(["Release train engineer", "Product owner"])
    assert_equal :portfolio_manager, H.role_key(["Solution train engineer"])
    assert_equal :member, H.role_key([])
    assert_equal "current_sprint", H.default_layout(:product_owner).first["key"]
  end


  def test_a_stored_layout_is_cleaned
    layout = [{ "key" => "due_week", "size" => "full" }, { "key" => "nope" }, { key: "due_week" }, { "key" => "assigned", "size" => "huge" }]
    assert_equal [{ "key" => "due_week", "size" => "full" }, { "key" => "assigned", "size" => "third" }], H.normalise(layout)
  end

  def test_the_member_start_is_three_to_a_row_as_on_the_board
    assert(H.default_layout(:member).all? { |w| w["size"] == "third" })
    assert_equal %w[quick_tasks mood assigned due_week projects time_week today_tomorrow news welcome files mail], H.default_layout(:member).map { |w| w["key"] }
  end

  # A widget from Add widget goes under all the others and stays there (16 November 2026, ADR 0039).
  def test_add_puts_new_widgets_under_the_others_once
    layout = H.add([{ "key" => "assigned", "size" => "half" }], %w[news assigned unknown news])
    assert_equal %w[assigned news], layout.map { |w| w["key"] }
    assert_equal [nil, 1], layout.map { |w| w["tail"] }
    assert_equal %w[assigned], H.remove(layout, "news").map { |w| w["key"] }
  end

  def test_a_later_widget_goes_under_an_earlier_one_and_a_moved_one_stays
    layout = H.add(H.add([{ "key" => "assigned", "size" => "half" }], %w[news]), %w[mood])
    assert_equal [%w[assigned], %w[news 1], %w[mood 2]], layout.map { |w| [w["key"], w["tail"]&.to_s].compact }
    # The grid sends the order back: a widget dragged above the added ones keeps them under it.
    saved = [layout[1], layout[2], { "key" => "due_week", "size" => "third" }]
    assert_equal %w[due_week news mood], H.normalise(saved).map { |w| w["key"] }
    # Moved by hand, an added widget loses its tail and stays where it was put.
    assert_equal %w[news assigned], H.normalise([{ "key" => "news", "size" => "third" }, { "key" => "assigned", "size" => "half" }]).map { |w| w["key"] }
  end

  def test_resize_goes_round
    assert_equal "half", H.next_size("third")
    assert_equal "third", H.next_size("full")
    assert_equal "half", H.next_size("odd")
  end

  # OpHome's widget picker: all its widgets in its eleven categories (Delivery and the Meetings calendar since 16 November 2026), each with a name, a line, where it comes from, an
  # icon, a data source and a partial.
  def test_the_picker_holds_every_widget_of_the_twin
    assert_equal %w[work portfolio train team control projects planning delivery time collaborate nextcloud], H::CATEGORIES
    assert_equal 64, H::WIDGETS.length
    texts = YAML.load_file(File.expand_path("../config/locales/en.yml", __dir__)).dig("en", "planniq", "home")
    views = File.expand_path("../app/views/planniq/home/widgets", __dir__)
    loaded = %w[assigned due_week overdue status_per_project mentions projects project_status milestones ways_of_working directorates
                today_tomorrow time_week news meetings meetings_calendar activity welcome mood files mail quick_tasks] + OpenProject::Planniq::HomePage::TEAM
    H::WIDGETS.each do |key, (category, size)|
      assert_includes H::CATEGORIES, category, key
      assert_includes H::SIZES, size, key
      %w[name desc from].each { |part| assert texts.dig("widgets", key, part).to_s.strip != "", "#{key}.#{part}" }
      assert OpenProject::Planniq::HomeIcons::ICONS.key?(key), "icon #{key}"
      assert loaded.include?(key) || OpenProject::Planniq::HomeWidgets.handles?(key) || OpenProject::Planniq::DeliveryWidgets.handles?(key), "data #{key}"
      assert File.exist?(File.join(views, "_#{key}.html.erb")), "partial #{key}"
    end
    H::CATEGORIES.each { |category| assert texts.dig("categories", category), category }
  end

  def test_categories_keep_the_catalogue_order
    groups = H.by_category
    assert_equal H::CATEGORIES, groups.keys
    assert_equal %w[files mail], groups["nextcloud"]
  end

  # A title the person gave a widget stays with it, trimmed to 80 characters; an empty one is dropped (12 November 2026).
  def test_a_widget_keeps_its_own_title
    layout = [{ "key" => "assigned", "size" => "third", "title" => "  My work  " }, { "key" => "due_week", "size" => "full", "title" => "" }, { "key" => "news", "title" => "x" * 90 }]
    out = H.normalise(layout)
    assert_equal "My work", out[0]["title"]
    refute out[1].key?("title")
    assert_equal 80, out[2]["title"].length
  end

  def test_greeting_and_week
    assert_equal %i[morning afternoon evening], [8, 13, 20].map { |h| H.greeting(h) }
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 16)], H.week(Date.new(2026, 10, 14)).values_at(0, -1)
  end
end
