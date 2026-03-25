require "bcrypt"
require_relative "base_controller"
require_relative "../database"

class UsersController < BaseController
  PER_PAGE = 10 # Number of users to show per page

  # Handles GET /users (List all users)
  def index
    # 1. Determine current page number
    page = (query_params["page"] || 1).to_i
    page = 1 if page < 1
    
    # 2. Calculate the "OFFSET" for SQL which denotes how many rows to skip
    offset = (page - 1) * PER_PAGE

    # 3. Figure out how many pages we have in total
    total = Database.query_one("SELECT COUNT(*) AS count FROM users")["count"].to_i
    total_pages = (total.to_f / PER_PAGE).ceil
    total_pages = 1 if total_pages < 1

    # 4. Fetch the data for the current page
    users = Database.query(
      "SELECT id, first_name, last_name, email, phone, dob, gender, address, role, created_at
       FROM users ORDER BY created_at DESC LIMIT $1 OFFSET $2",
      [PER_PAGE, offset]
    )

    # 5. Render the view passing down the dataset and pagination calculations
    render "users/index", users: users, page: page, total_pages: total_pages
  end

  # Handles GET /users/new
  def new
    render "users/form", user: nil, errors: []
  end

  # Handles POST /users
  def create
    require_csrf!
    p = body_params
    errors = validate_user(p)

    unless errors.empty?
      render "users/form", user: p, errors: errors
      return
    end

    hashed = BCrypt::Password.create(p["password"])

    begin
      Database.query(
        "INSERT INTO users (first_name, last_name, email, password, phone, dob, gender, address, role)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)",
        [
          p["first_name"].strip, p["last_name"].strip, p["email"].strip.downcase,
          hashed,
          nullable(p["phone"]), nullable(p["dob"]), nullable(p["gender"]),
          nullable(p["address"]), p["role"]
        ]
      )
    rescue PG::UniqueViolation
      render "users/form", user: p, errors: ["Email already exists."]
      return
    end

    redirect "/users", {type: "success", message: "User created successfully."}
  end

  # Handles GET /users/:id/edit
  def edit
    user = Database.query_one("SELECT * FROM users WHERE id = $1", [params["id"]])
    unless user
      redirect "/users", {type: "error", message: "User not found."}
      return
    end
    
    # Render the same form template used for "new", but pass the existing user to it
    render "users/form", user: user, errors: []
  end

  # Handles POST /users/:id/update
  def update
    require_csrf!
    p = body_params
    errors = validate_user(p, editing: true, user_id: params["id"])

    unless errors.empty?
      p["id"] = params["id"]
      render "users/form", user: p, errors: errors
      return
    end

    fields = [
      "first_name = $1", "last_name = $2", "email = $3",
      "phone = $4", "dob = $5", "gender = $6", "address = $7",
      "role = $8", "updated_at = CURRENT_TIMESTAMP"
    ]
    values = [
      p["first_name"].strip, p["last_name"].strip, p["email"].strip.downcase,
      nullable(p["phone"]), nullable(p["dob"]), nullable(p["gender"]),
      nullable(p["address"]), p["role"]
    ]

    if p["password"] && !p["password"].empty?
      fields << "password = $9"
      values << BCrypt::Password.create(p["password"])
      values << params["id"]
      set_clause = fields.join(", ")
      sql = "UPDATE users SET #{set_clause} WHERE id = $10"
    else
      values << params["id"]
      set_clause = fields.join(", ")
      sql = "UPDATE users SET #{set_clause} WHERE id = $9"
    end

    begin
      Database.query(sql, values)
    rescue PG::UniqueViolation
      p["id"] = params["id"]
      render "users/form", user: p, errors: ["Email already exists."]
      return
    end

    redirect "/users", {type: "success", message: "User updated successfully."}
  end

  # Handles POST /users/:id/delete
  def delete
    require_csrf!
    Database.query("DELETE FROM users WHERE id = $1", [params["id"]])
    redirect "/users", {type: "success", message: "User deleted."}
  end

  private

  def nullable(val)
    val.to_s.strip.empty? ? nil : val.strip
  end

  def validate_user(p, editing: false, user_id: nil)
    errors = []
    errors << "First name is required." if p["first_name"].to_s.strip.empty?
    errors << "Last name is required." if p["last_name"].to_s.strip.empty?
    errors << "Email is required." if p["email"].to_s.strip.empty?
    errors << "Invalid email format." if !p["email"].to_s.strip.empty? && p["email"] !~ /\A[\w+\-.]+@[a-z\d\-]+(\.[a-z\d\-]+)*\.[a-z]+\z/i
    unless editing
      errors << "Password is required." if p["password"].to_s.empty?
    end
    errors << "Password must be at least 6 characters." if !p["password"].to_s.empty? && p["password"].to_s.length < 6
    errors << "Invalid role." unless %w[super_admin artist_manager artist].include?(p["role"].to_s)
    errors << "Invalid gender." if !p["gender"].to_s.strip.empty? && !%w[m f o].include?(p["gender"].strip)
    errors
  end
end
