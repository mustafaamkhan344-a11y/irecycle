# frozen_string_literal: true

Rails.application.routes.draw do
  root "forecasts#index"
  get "forecast", to: "forecasts#show", as: :forecast
end
