class Router
  # Represents a single route mapping an HTTP method and path pattern to a controller and action.
  Route = Struct.new(:method, :pattern, :controller_class, :action, :roles, keyword_init: true)

  def initialize
    @routes = []
  end

  # Adds a new route to the route table.
  def add(method, path, controller_class, action, roles: nil)
    # Convert path definitions like "/users/:id" into regular expressions for matching runtime requests.
    pattern = path_to_regex(path)
    @routes << Route.new(method: method, pattern: pattern, controller_class: controller_class, action: action, roles: roles)
  end

  # Syntactic sugar for GET and POST requests
  def get(path, controller_class, action, **opts)  = add("GET", path, controller_class, action, **opts)
  def post(path, controller_class, action, **opts) = add("POST", path, controller_class, action, **opts)

  # Finds the first route that matches both the HTTP method (GET/POST) and the requested path.
  def resolve(method, path)
    @routes.each do |route|
      next unless route.method == method
      
      # Try matching the current request path against the route's regular expression
      match = route.pattern.match(path)
      next unless match

      # Extract named capture groups (e.g. the :id part) into a params hash.
      # Example: "/users/5" match against "/users/:id" captures 5 as "id".
      params = {}
      match.named_captures.each { |k, v| params[k] = v }
      return [route, params]
    end
    nil
  end

  private

  # Converts a path like "/users/:id/edit" into a Ruby Regular Expression
  # which matches the start and end of strings exactly (\A and \z)
  # and defines a named capture group `(?<id>\d+)` for the variable segment.
  def path_to_regex(path)
    escaped = path.gsub(/:([\w]+)/) { "(?<#{$1}>\\d+)" }
    Regexp.new("\\A#{escaped}\\z")
  end
end
