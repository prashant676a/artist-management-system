require "bcrypt"
require_relative "base_controller"
require_relative "../database"

class AuthController < BaseController
  def root
    if current_user
      redirect "/dashboard"
    else
      redirect "/login"
    end
  end

  def login_form
    redirect("/dashboard") and return if current_user
    render "auth/login"
  end

  def login
    p = body_params
    email = p["email"].to_s.strip
    password = p["password"].to_s

    if email.empty? || password.empty?
      redirect "/login", {type: "error", message: "Email and password are required."}
      return
    end

    user = Database.query_one("SELECT * FROM users WHERE email = $1", [email])

    unless user && BCrypt::Password.new(user["password"]) == password
      redirect "/login", {type: "error", message: "Invalid email or password."}
      return
    end

    sid = @session_store.create
    sess = @session_store.get(sid)
    sess[:user_id] = user["id"].to_i
    @session_id = sid
    set_session_cookie
    redirect "/dashboard"
  end

  def register_form
    redirect("/dashboard") and return if current_user
    render "auth/register"
  end

  def register
    require_csrf!

    p = body_params
    errors = validate_registration(p)

    unless errors.empty?
      redirect "/register", {type: "error", message: errors.join(" ")}
      return
    end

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

  def logout
    if @session
      @session.delete(:user_id)
      @session.delete(:csrf_token)
    end
    redirect "/login", {type: "success", message: "You have been logged out."}
  end

  def dashboard
    case current_user["role"]
    when "super_admin"
      redirect "/users"
    when "artist_manager"
      redirect "/artists"
    when "artist"
      if current_user["artist_id"]
        redirect "/artists/#{current_user["artist_id"]}/songs"
      else
        redirect "/login", {type: "error", message: "Your account is not linked to an artist. Please contact an admin."}
      end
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
