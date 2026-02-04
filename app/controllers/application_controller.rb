# frozen_string_literal: true

# Base controller for the application. No forecast logic; subclasses (e.g. ForecastsController) handle requests.
class ApplicationController < ActionController::Base
  default_form_builder nil
end
