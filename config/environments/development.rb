require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = true
  config.eager_load = false
  config.consider_all_requests_local = true
  config.server_timing = true

  if Rails.root.join("tmp/caching-dev.txt").exist?
    config.public_file_server.headers = { "cache-control" => "public, max-age=#{2.days.to_i}" }
  else
    config.action_controller.perform_caching = false
  end

  # Allowed hosts — ngrok + localhost
  config.hosts << "expediential-gregory-berserkly.ngrok-free.app"
  config.hosts << "expediential-gregory-berserkly.ngrok-free.dev"
  config.hosts << "localhost"

  config.cache_store = :memory_store
  config.active_storage.service = :local
  config.action_dispatch.cookies_same_site_protection = :lax
  config.action_mailer.raise_delivery_errors = false
  config.action_mailer.perform_caching = false
  config.action_mailer.default_url_options = { host: "localhost", port: 3000 }

  # Development: use letter_opener gem to preview emails in browser
  # OR use real SMTP (Gmail) by setting SMTP_* env vars in .env
  if ENV["SMTP_USERNAME"].present?
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.perform_deliveries = true
    config.action_mailer.smtp_settings = {
      address:              "smtp.gmail.com",
      port:                 587,
      domain:               "moderaai.com",
      user_name:            ENV["SMTP_USERNAME"],
      password:             ENV["SMTP_PASSWORD"],
      authentication:       :plain,
      enable_starttls_auto: true
    }
  else
    # No SMTP configured — log emails to Rails console instead
    config.action_mailer.delivery_method  = :letter_opener_web rescue :test
    config.action_mailer.perform_deliveries = true
  end
  config.active_support.deprecation = :log
  config.active_record.migration_error = :page_load
  config.active_record.verbose_query_logs = true
  config.active_record.query_log_tags_enabled = true
  config.active_job.verbose_enqueue_logs = true
  config.action_dispatch.verbose_redirect_logs = true
  config.action_view.annotate_rendered_view_with_filenames = true
  config.action_controller.raise_on_missing_callback_actions = true
end
