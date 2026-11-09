# frozen_string_literal: true

module Planniq
  # The delivering side agrees to a dependency (9 November 2026, ADR 0039), from the Dependencies card.
  class DependenciesController < ::ApplicationController
    no_authorization_required! :agree

    def agree
      relation = ::Relation.find(params[:id])
      return deny_access unless OpenProject::Planniq::Dependencies.may_agree?(relation, User.current)

      OpenProject::Planniq::Dependencies.agree!(relation)
      flash[:notice] = t("planniq.dependencies.agreed")
      redirect_back(fallback_location: home_path)
    end
  end
end
