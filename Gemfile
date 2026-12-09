source "https://rubygems.org"
ruby "3.3.14"

gem "rails", "~> 8.1.4"
gem "pg", "~> 1.5"
gem "puma", ">= 5.0"
gem "bootsnap", require: false
gem "tzinfo-data", platforms: %i[windows jruby]

gem "bcrypt", "~> 3.1.7"
gem "jwt", "~> 2.8"
gem "rack-cors"
gem "pundit", "~> 2.4"
gem "rack-attack", "~> 6.7"

group :development, :test do
  gem "debug", platforms: %i[mri windows]

  # Calidad y seguridad (se ejecutan en CI: .github/workflows/ci.yml)
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails-omakase", require: false
end

group :test do
  gem "rspec-rails", "~> 8.0"
  gem "rswag-specs"
  gem "factory_bot_rails", "~> 6.4"
end

gem "rswag-api"
gem "rswag-ui"
