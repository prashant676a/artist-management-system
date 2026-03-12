require "erb"
require "cgi"
require_relative "../helpers"

class BaseController
  attr_reader :request, :params, :session, :current_user

  VIEWS_DIR = File.expand_path("../../views", __dir__)

  def initialize(request:, params:, session:, current_user:, session_store:, session_id:, response:)
    @request = request
    @params = params
    @session = session || {}
    @current_user = current_user
    @session_store = session_store
    @session_id = session_id
    @response = response
    @flash = @session.delete(:flash)
  end

  private

  def render(template, locals = {})
    locals[:current_user] = @current_user
    locals[:flash] = @flash
    locals[:csrf_token] = ensure_csrf_token

    content = render_template(template, locals)
    layout = File.read(File.join(VIEWS_DIR, "layout.erb"))
    body = ERB.new(layout).result(binding_with(content: content, **locals))

    @response.status = 200
    @response["Content-Type"] = "text/html; charset=utf-8"
    @response.body = body
  end

  def render_template(template, locals = {})
    path = File.join(VIEWS_DIR, "#{template}.erb")
    erb = ERB.new(File.read(path))
    erb.result(binding_with(**locals))
  end

  def redirect(path, flash_msg = nil)
    @session[:flash] = flash_msg if flash_msg
    @response.status = 302
    @response["Location"] = path
  end

  def set_session_cookie
    @response.cookies << WEBrick::Cookie.new(SessionStore::COOKIE_NAME, @session_id).tap do |c|
      c.path = "/"
      c.max_age = 86400
    end
  end

  def clear_session_cookie
    @response.cookies << WEBrick::Cookie.new(SessionStore::COOKIE_NAME, "").tap do |c|
      c.path = "/"
      c.max_age = 0
    end
  end

  def ensure_csrf_token
    @session[:csrf_token] ||= Helpers.generate_csrf_token
    @session[:csrf_token]
  end

  def valid_csrf?
    submitted = body_params["csrf_token"]
    expected = @session[:csrf_token]
    submitted && expected && secure_compare(submitted, expected)
  end

  def require_csrf!
    unless valid_csrf?
      @session[:flash] = {type: "error", message: "Invalid form submission. Please try again."}
      redirect(request.path)
      throw :halt
    end
  end

  def body_params
    @body_params ||= parse_body
  end

  def query_params
    @query_params ||= CGI.parse(request.query_string || "").transform_values(&:first)
  end

  def h(text)
    Helpers.h(text)
  end

  def binding_with(**locals)
    b = binding
    locals.each { |k, v| b.local_variable_set(k, v) }
    b
  end

  def secure_compare(a, b)
    return false if a.bytesize != b.bytesize
    a.bytes.zip(b.bytes).reduce(0) { |acc, (x, y)| acc | (x ^ y) } == 0
  end

  def parse_body
    body = request.body
    return {} unless body

    content_type = request["Content-Type"] || ""

    if content_type.include?("multipart/form-data")
      parse_multipart(body, content_type)
    else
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
