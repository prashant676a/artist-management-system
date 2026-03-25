require "erb"
require "cgi"
require_relative "../helpers"

class BaseController
  # Exposed variables available to child controllers (e.g., AuthController)
  attr_reader :request, :params, :session, :current_user

  VIEWS_DIR = File.expand_path("../../views", __dir__)

  # The initializer takes values constructed by `server.rb` during the request flow
  def initialize(request:, params:, session:, current_user:, session_store:, session_id:, response:)
    @request = request
    @params = params
    @session = session || {}
    @current_user = current_user
    @session_store = session_store
    @session_id = session_id
    @response = response
    
    # Store flash (temporary messages) locally and remove it from the session hash 
    # to guarantee we only display it once on the front end.
    @flash = @session.delete(:flash)
  end

  private

  # Main mechanism to render HTML back to the browser.
  # Compiles an ERB template, passing the `locals` as variables available within the template.
  def render(template, locals = {})
    # Always inject current user, flash messages, and CSRF protection token into views
    locals[:current_user] = @current_user
    locals[:flash] = @flash
    locals[:csrf_token] = ensure_csrf_token

    # 1. Render the inner content page (e.g. `users/index.erb`)
    content = render_template(template, locals)
    
    # 2. Render the outer `layout.erb` template, injecting the inner content via `<%= content %>`
    layout = File.read(File.join(VIEWS_DIR, "layout.erb"))
    body = ERB.new(layout).result(binding_with(content: content, **locals))

    # Construct the final HTTP Response map expected by WEBrick
    @response.status = 200
    @response["Content-Type"] = "text/html; charset=utf-8"
    @response.body = body
  end

  def render_template(template, locals = {})
    path = File.join(VIEWS_DIR, "#{template}.erb")
    erb = ERB.new(File.read(path))
    erb.result(binding_with(**locals))
  end

  # Interrupts request to perform a standard HTTP redirect (302)
  def redirect(path, flash_msg = nil)
    # Persist the flash message across requests by putting it in the session
    @session[:flash] = flash_msg if flash_msg
    @response.status = 302
    @response["Location"] = path
  end

  # Forces the browser to persist the specific session identifier
  def set_session_cookie
    @response.cookies << WEBrick::Cookie.new(SessionStore::COOKIE_NAME, @session_id).tap do |c|
      c.path = "/"
      c.max_age = 86400
    end
  end

  # Used during logout to instruct browser to destroy cookie
  def clear_session_cookie
    @response.cookies << WEBrick::Cookie.new(SessionStore::COOKIE_NAME, "").tap do |c|
      c.path = "/"
      c.max_age = 0
    end
  end

  # CSRF is Cross-Site Request Forgery.
  # Automatically generate a unique token for the user's session. They must pass it back.
  def ensure_csrf_token
    @session[:csrf_token] ||= Helpers.generate_csrf_token
    @session[:csrf_token]
  end

  # Compare token sent in via forms `body_params["csrf_token"]` vs. token saved to server memory side
  def valid_csrf?
    submitted = body_params["csrf_token"]
    expected = @session[:csrf_token]
    submitted && expected && secure_compare(submitted, expected)
  end

  # Throws the entire request out if security checks fail during POST
  def require_csrf!
    unless valid_csrf?
      @session[:flash] = {type: "error", message: "Invalid form submission. Please try again."}
      redirect(request.path)
      # Execution immediately stops here and goes back to `catch(:halt)` from server.rb
      throw :halt
    end
  end

  # Retrieves cached form submission params
  def body_params
    @body_params ||= parse_body
  end

  # Retrieves variables stored in the URL query string (e.g. ?search=hello)
  def query_params
    @query_params ||= CGI.parse(request.query_string || "").transform_values(&:first)
  end

  # Sanitizes HTML tags in strings to prevent XSS (Cross-Site Scripting)
  def h(text)
    Helpers.h(text)
  end

  # Uses a custom binding variable hack so we can make locals automatically accessible in ERB templates
  def binding_with(**locals)
    b = binding
    locals.each { |k, v| b.local_variable_set(k, v) }
    b
  end

  # Secures the token equality check against timing-based attacks
  def secure_compare(a, b)
    return false if a.bytesize != b.bytesize
    a.bytes.zip(b.bytes).reduce(0) { |acc, (x, y)| acc | (x ^ y) } == 0
  end

  # Interrogates WEBrick's request.body stream to determine incoming parameters
  def parse_body
    body = request.body
    return {} unless body

    content_type = request["Content-Type"] || ""

    # Special handling needed if someone inputs a <form enctype="multipart/form-data">
    if content_type.include?("multipart/form-data")
      parse_multipart(body, content_type)
    else
      # Simple query string parsing form `x-www-form-urlencoded`
      CGI.parse(body).transform_values(&:first)
    end
  end

  def parse_multipart(body, content_type)
    boundary = content_type[/boundary=(.+)/, 1]
    return {} unless boundary

    parts = body.split("--#{boundary}")
    result = {}

    parts.each do |part|
      next if part.strip.empty? || part.strip == "--"

      header_body = part.split("\r\n\r\n", 2)
      next unless header_body.length == 2

      headers = header_body[0]
      content = header_body[1].chomp("\r\n")

      name = headers[/name="([^"]*)"/, 1]
      filename = headers[/filename="([^"]*)"/, 1]

      next unless name

      if filename && !filename.empty?
        result[name] = {filename: filename, data: content}
      else
        result[name] = content
      end
    end

    result
  end
end
