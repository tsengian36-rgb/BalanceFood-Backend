Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.active_support.report_deprecations = false

  # Logs a la salida estándar: Render (y cualquier PaaS) los muestra en su panel.
  config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.log_tags = [:request_id]

  # Render termina TLS en su proxy y reenvía la petición por HTTP con X-Forwarded-Proto.
  # assume_ssl evita bucles de redirección; el chequeo de salud /up no se redirige.
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.active_record.dump_schema_after_migration = false
  config.i18n.fallbacks = true
  config.hosts.clear
end
