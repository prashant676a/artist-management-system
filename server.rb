require "webrick"
require_relative "lib/database"
require_relative "lib/router"
require_relative "lib/session_store"
require_relative "lib/helpers"
require_relative "lib/controllers/base_controller"
require_relative "lib/controllers/auth_controller"
require_relative "lib/controllers/users_controller"
require_relative "lib/controllers/artists_controller"
require_relative "lib/controllers/songs_controller"

SESSION_STORE = SessionStore.new
ROUTER = Router.new

# Auth routes (public)
ROUTER.get  "/",         AuthController, :root
ROUTER.get  "/login",    AuthController, :login_form
ROUTER.post "/login",    AuthController, :login
ROUTER.get  "/register", AuthController, :register_form
ROUTER.post "/register", AuthController, :register
ROUTER.get  "/logout",   AuthController, :logout

# Dashboard
ROUTER.get "/dashboard", AuthController, :dashboard, roles: %w[super_admin artist_manager artist]

# Users (super_admin only)
ROUTER.get  "/users",            UsersController, :index,  roles: %w[super_admin]
ROUTER.get  "/users/new",        UsersController, :new,    roles: %w[super_admin]
ROUTER.post "/users",            UsersController, :create, roles: %w[super_admin]
ROUTER.get  "/users/:id/edit",   UsersController, :edit,   roles: %w[super_admin]
ROUTER.post "/users/:id/update", UsersController, :update, roles: %w[super_admin]
ROUTER.post "/users/:id/delete", UsersController, :delete, roles: %w[super_admin]

# Artists
ROUTER.get  "/artists",              ArtistsController, :index,      roles: %w[super_admin artist_manager artist]
ROUTER.get  "/artists/new",          ArtistsController, :new,        roles: %w[artist_manager]
ROUTER.get  "/artists/export_csv",   ArtistsController, :export_csv, roles: %w[artist_manager]
ROUTER.post "/artists/import_csv",   ArtistsController, :import_csv, roles: %w[artist_manager]
ROUTER.post "/artists",              ArtistsController, :create,     roles: %w[artist_manager]
ROUTER.get  "/artists/:id/edit",     ArtistsController, :edit,       roles: %w[artist_manager]
ROUTER.post "/artists/:id/update",   ArtistsController, :update,     roles: %w[artist_manager]
ROUTER.post "/artists/:id/delete",   ArtistsController, :delete,     roles: %w[artist_manager]

# Songs
ROUTER.get  "/artists/:id/songs",              SongsController, :index,  roles: %w[super_admin artist_manager artist]
ROUTER.get  "/artists/:id/songs/new",           SongsController, :new,    roles: %w[artist]
ROUTER.post "/artists/:id/songs",               SongsController, :create, roles: %w[artist]
ROUTER.get  "/artists/:id/songs/:sid/edit",     SongsController, :edit,   roles: %w[artist]
ROUTER.post "/artists/:id/songs/:sid/update",   SongsController, :update, roles: %w[artist]
ROUTER.post "/artists/:id/songs/:sid/delete",   SongsController, :delete, roles: %w[artist]

server = WEBrick::HTTPServer.new(Port: ENV.fetch("PORT", 3000).to_i, Logger: WEBrick::Log.new($stdout, WEBrick::Log::INFO))

server.mount("/public", WEBrick::HTTPServlet::FileHandler, File.join(__dir__, "public"))

server.mount_proc("/") do |req, res|
  path = req.path.chomp("/")
  path = "/" if path.empty?
  method = req.request_method

  route_match = ROUTER.resolve(method, path)

  unless route_match
    res.status = 404
    res["Content-Type"] = "text/html"
    res.body = "<h1>404 Not Found</h1>"
    next
  end

  route, url_params = route_match
  session_id = SESSION_STORE.session_id_from_cookies(req["Cookie"])
  session = session_id ? SESSION_STORE.get(session_id) : nil
  new_session = false

  unless session
    session_id = SESSION_STORE.create
    session = SESSION_STORE.get(session_id)
    new_session = true
  end

  current_user = nil
  if session[:user_id]
    current_user = Database.query_one("SELECT * FROM users WHERE id = $1", [session[:user_id]])
  end

  if route.roles
    unless current_user
      res.status = 302
      res["Location"] = "/login"
      next
    end

    unless route.roles.include?(current_user["role"])
      res.status = 403
      res["Content-Type"] = "text/html"
      res.body = "<h1>403 Forbidden</h1><p>You do not have permission to access this page.</p><a href='/dashboard'>Back to dashboard</a>"
      next
    end
  end

  merged_params = url_params.merge(CGI.parse(req.query_string || "").transform_values(&:first))

  controller = route.controller_class.new(
    request: req,
    params: merged_params,
    session: session,
    current_user: current_user,
    session_store: SESSION_STORE,
    session_id: session_id,
    response: res
  )

  catch(:halt) { controller.send(route.action) }

  already_set = res.cookies.any? { |c| c.name == SessionStore::COOKIE_NAME }
  if new_session && !already_set
    res.cookies << WEBrick::Cookie.new(SessionStore::COOKIE_NAME, session_id).tap do |c|
      c.path = "/"
      c.max_age = 86400
    end
  end
end

trap("INT") { server.shutdown }
trap("TERM") { server.shutdown }

puts "Artist Management System running at http://localhost:#{server.config[:Port]}"
server.start
