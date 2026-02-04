# frozen_string_literal: true

# Serves the forecast UI: address form and forecast result (with optional cache indicator).
# Thin controller: validates input, calls ForecastFacade, sets instance vars and flash, renders view.
# No business logic; all orchestration and error handling live in ForecastFacade and services.
class ForecastsController < ApplicationController
  # Renders the address input form. No forecast data.
  def index
  end

  # Resolves address via ForecastFacade and renders show (forecast) or index (error).
  # - Blank address: 422, flash alert, render index.
  # - Success: 200, @forecast, @from_cache, @resolved_address, render show.
  # - Failure (geocode or weather): 422, flash with error_message, render index.
  def show
    address = params[:address].to_s.strip
    if address.blank?
      flash.now[:alert] = "Please enter an address."
      render :index, status: :unprocessable_entity
      return
    end

    result = ForecastFacade.forecast_for_address(address)

    if result.success?
      @forecast = result.forecast
      @from_cache = result.from_cache
      @resolved_address = result.resolved_address
    else
      flash.now[:alert] = result.error_message
      render :index, status: :unprocessable_entity
    end
  end
end
