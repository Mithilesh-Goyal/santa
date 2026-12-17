Rails.application.config.dartsass.builds = { "application.scss" => "application.css" }
Rails.application.config.dartsass.build_options = %w[--style=compressed --no-source-map --quiet-deps --silence-deprecation=import --silence-deprecation=global-builtin --silence-deprecation=color-functions]
