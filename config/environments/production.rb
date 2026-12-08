Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.active_support.report_deprecations = false

  # Logs a la salida estándar: `docker logs` (o el panel del PaaS) los muestra.
  config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.log_tags = [:request_id]

  # El proxy inverso (Nginx del servidor o Render) termina TLS y reenvía por HTTP con X-Forwarded-Proto.
  # assume_ssl evita bucles de redirección; el chequeo de salud /up no se redirige.
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.active_record.dump_schema_after_migration = false
  config.i18n.fallbacks = true
  config.hosts.clear
end
