# frozen_string_literal: true

source "https://rubygems.org"

ruby "~> 3.4.3"

gem "rails", "~> 8.0.2"
gem "sqlite3", "~> 2.6"
gem "puma", ">= 6.4"
gem "geocoder"
gem "httpx"

group :development, :test do
  gem "debug", platforms: %i[ mri ]
  gem "rspec-rails", "~> 7.0"
  gem "webmock"
end

group :development do
  gem "web-console"
end
