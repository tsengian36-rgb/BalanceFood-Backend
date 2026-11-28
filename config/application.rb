require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
require "rails/test_unit/railtie"

Bundler.require(*Rails.groups)

module Balancefood
  class Application < Rails::Application
    config.load_defaults 7.1
    config.api_only = true
    config.time_zone = "America/Santiago"
    config.i18n.default_locale = :es
    config.i18n.available_locales = %i[es en]
    config.generators { |g| g.test_framework :rspec }
    config.autoload_lib(ignore: %w[assets tasks])
  end
end
