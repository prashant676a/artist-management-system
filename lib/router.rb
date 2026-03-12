class Router
  Route = Struct.new(:method, :pattern, :controller_class, :action, :roles, keyword_init: true)

  def initialize
    @routes = []
  end

  def add(method, path, controller_class, action, roles: nil)
    pattern = path_to_regex(path)
    @routes << Route.new(method: method, pattern: pattern, controller_class: controller_class, action: action, roles: roles)
  end

  def get(path, controller_class, action, **opts)  = add("GET", path, controller_class, action, **opts)
  def post(path, controller_class, action, **opts) = add("POST", path, controller_class, action, **opts)

  def resolve(method, path)
    @routes.each do |route|
      next unless route.method == method
      match = route.pattern.match(path)
      next unless match

      params = {}
      match.named_captures.each { |k, v| params[k] = v }
      return [route, params]
    end
    nil
  end

  private

  def path_to_regex(path)
    escaped = path.gsub(/:([\w]+)/) { "(?<#{$1}>\\d+)" }
    Regexp.new("\\A#{escaped}\\z")
  end
end
