require "bcrypt"
require_relative "base_controller"
require_relative "../database"

# Handles user registration, login, logout, and initial dashboard redirection
class AuthController < BaseController
  # Handles GET /
  def root
    if current_user
      redirect "/dashboard"
    else
      redirect "/login"
    end
  end

  # Handles GET /login
  def login_form
    # If the user is already logged in, redirect them away from the login page
    redirect("/dashboard") and return if current_user
    render "auth/login"
  end

  # Handles POST /login
  def login
    p = body_params # retrieve submitted form data
    email = p["email"].to_s.strip
    password = p["password"].to_s

    # Basic server-side validation
    if email.empty? || password.empty?
      redirect "/login", {type: "error", message: "Email and password are required."}
      return
    end

    # Fetch the user record from the database by their email
    user = Database.query_one("SELECT * FROM users WHERE email = $1", [email])

    # Check if user exists AND if the provided password matches the hashed password in DB
    unless user && BCrypt::Password.new(user["password"]) == password
      # We deliberately use a generic error message so we don't leak whether an email exists or not
      redirect "/login", {type: "error", message: "Invalid email or password."}
      return
    end

    # Authentication successful: create a new session
    sid = @session_store.create
    sess = @session_store.get(sid)
    sess[:user_id] = user["id"].to_i # Store the user ID in the server-side session hash
    @session_id = sid

    # Instruct BaseController to send the session_id back to the browser as a cookie
    set_session_cookie 
    
    # Redirect user into the app
    redirect "/dashboard"
  end

  # Handles GET /register
  def register_form
    redirect("/dashboard") and return if current_user
    render "auth/register"
  end

  # Handles POST /register
  def register
    # Prevent Cross-Site Request Forgery attacks for this state-changing action
    require_csrf!

    p = body_params
    errors = validate_registration(p)

    unless errors.empty?
      redirect "/register", {type: "error", message: "Validation failed: #{errors.join(' ')}"}
      return
    end

    # Securely hash the password before saving it to the database using bcrypt
    hashed = BCrypt::Password.create(p["password"])

    begin
      Database.query(
        "INSERT INTO users (first_name, last_name, email, password, phone, dob, gender, address, role)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)",
        [
          p["first_name"].strip, p["last_name"].strip, p["email"].strip.downcase,
          hashed, p["phone"].to_s.strip.empty? ? nil : p["phone"].strip,
          p["dob"].to_s.strip.empty? ? nil : p["dob"].strip,
          p["gender"].to_s.strip.empty? ? nil : p["gender"].strip,
          p["address"].to_s.strip.empty? ? nil : p["address"].strip,
          "artist"
        ]
      )
    rescue PG::UniqueViolation
      redirect "/register", {type: "error", message: "An account with that email already exists."}
      return
    end

    redirect "/login", {type: "success", message: "Registration successful! Please log in."}
  end

  # Handles GET /logout
  def logout
    if @session
      # Remove user session data from memory
      @session.delete(:user_id)
      @session.delete(:csrf_token)
    end
    # The actual cookie removal is handled implicitly or explicitly if `clear_session_cookie` was called.
    # Currently handled by destroying the server-side session, rendering the client cookie useless.
    redirect "/login", {type: "success", message: "You have been logged out."}
  end

  # Handles GET /dashboard
  def dashboard
    case current_user["role"]
    when "super_admin"
      redirect "/users"
    when "artist_manager"
      redirect "/artists"
    when "artist"
      redirect "/artists"
    else
      redirect "/login"
    end
  end

  private

  def validate_registration(p)
    errors = []
    errors << "First name is required." if p["first_name"].to_s.strip.empty?
    errors << "Last name is required." if p["last_name"].to_s.strip.empty?
    errors << "Email is required." if p["email"].to_s.strip.empty?
    errors << "Invalid email format." if !p["email"].to_s.strip.empty? && p["email"] !~ /\A[\w+\-.]+@[a-z\d\-]+(\.[a-z\d\-]+)*\.[a-z]+\z/i
    errors << "Password is required." if p["password"].to_s.empty?
    errors << "Password must be at least 6 characters." if p["password"].to_s.length < 6 && !p["password"].to_s.empty?
    errors << "Passwords do not match." if p["password"] != p["password_confirmation"]
    errors << "Invalid gender." if !p["gender"].to_s.strip.empty? && !%w[m f o].include?(p["gender"].strip)
    errors
  end
end
