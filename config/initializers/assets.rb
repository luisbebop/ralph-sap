# Be sure to restart your server when you modify this file.

# Version of your assets, change this if you want to expire all your assets.
Rails.application.config.assets.version = "1.0"

# Add additional assets to the asset load path.
# Rails.application.config.assets.paths << Emoji.images_path

# Exclude the stylesheets folder from Propshaft since we use cssbundling-rails
# The compiled CSS is output to app/assets/builds/ which is already in the asset paths
Rails.application.config.assets.excluded_paths << Rails.root.join("app/assets/stylesheets")
