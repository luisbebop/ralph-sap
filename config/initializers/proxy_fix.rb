# Fix for running behind Sprite reverse proxy
# The Sprite proxy doesn't forward X-Forwarded-Host, so we hardcode the external hostname

class ProxyFix
  # Set this to your Sprite's external hostname
  EXTERNAL_HOST = "sap-blpbj.sprites.app"

  def initialize(app)
    @app = app
  end

  def call(env)
    # Override HTTP_HOST with the external hostname
    env["HTTP_HOST"] = EXTERNAL_HOST

    # Use HTTPS scheme (Sprite proxy terminates SSL)
    if env["HTTP_X_FORWARDED_PROTO"].present?
      env["rack.url_scheme"] = env["HTTP_X_FORWARDED_PROTO"].split(",").first.strip
    else
      env["rack.url_scheme"] = "https"
    end

    @app.call(env)
  end
end

Rails.application.config.middleware.insert_before 0, ProxyFix
