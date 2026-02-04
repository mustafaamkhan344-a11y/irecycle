# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForecastsController do
  describe "GET #index" do
    it "returns success" do
      get :index
      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET #show" do
    context "with blank address" do
      it "renders index with alert and 422" do
        get :show, params: { address: "   " }
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash[:alert]).to include("Please enter an address")
      end
    end

    context "with valid address" do
      let(:forecast) do
        ForecastResult.new(
          current_temperature_f: 72,
          high_f: 78,
          low_f: 58,
          condition: "Clear",
          daily_forecasts: [],
          resolved_location: "Cupertino, CA",
          from_cache: false
        )
      end
      let(:facade_result) do
        ForecastFacade::Result.new(
          success?: true,
          forecast: forecast,
          from_cache: false,
          resolved_address: "Cupertino, CA",
          error_message: nil
        )
      end

      before do
        allow(ForecastFacade).to receive(:forecast_for_address).with("Cupertino CA").and_return(facade_result)
      end

      it "renders show with forecast and no cache badge" do
        get :show, params: { address: "Cupertino CA" }
        expect(response).to have_http_status(:ok)
      end
    end

    context "when forecast fails (geocoding or weather error)" do
      before do
        allow(ForecastFacade).to receive(:forecast_for_address).with("Bad Address").and_return(
          ForecastFacade::Result.new(
            success?: false,
            forecast: nil,
            from_cache: false,
            resolved_address: nil,
            error_message: "Could not resolve address. Please check the address and try again."
          )
        )
      end

      it "renders index with 422 and flash alert" do
        get :show, params: { address: "Bad Address" }
        expect(response).to have_http_status(:unprocessable_content)
        expect(flash[:alert]).to include("Could not resolve address")
      end
    end
  end
end
