# frozen_string_literal: true

class CanonicalHostRedirect
  CANONICAL_HOST = "fiat.watch"
  CANONICAL_ORIGIN = "https://#{CANONICAL_HOST}"
  REDIRECT_HOST = "www.#{CANONICAL_HOST}"

  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)
    return @app.call(env) unless request.host == REDIRECT_HOST

    [
      301,
      {
        "location" => "#{CANONICAL_ORIGIN}#{request.fullpath}",
        "content-type" => "text/html; charset=utf-8",
        "content-length" => "0"
      },
      []
    ]
  end
end
