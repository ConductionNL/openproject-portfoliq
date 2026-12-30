# frozen_string_literal: true

module OpenProject
  module Planniq
    # What one person keeps for themselves (starred dashboards, saved views of Projects), in OpenProject's own user
    # preferences, so it goes with the account and needs no table. Needs Rails.
    module Preferences
      class << self
        def read(user, key) = Array(user.pref.settings[key.to_s])

        def write(user, key, list)
          pref = user.pref
          pref.settings = pref.settings.merge(key.to_s => list)
          pref.save(validate: false)
        end
      end
    end
  end
end
