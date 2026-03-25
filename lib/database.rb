require "pg"

# A minimal wrapper around the Postgres 'pg' gem
module Database
  @conn = nil

  # Establishes a singleton connection to the database
  # Defaults to standard Postgres environment variables if available
  def self.connection
    @conn ||= PG.connect(
      dbname: ENV.fetch("DB_NAME", "artist_management"),
      host: ENV.fetch("DB_HOST", "/var/run/postgresql"),
      port: ENV.fetch("DB_PORT", "5432"),
      user: ENV.fetch("DB_USER", ENV["USER"]),
      password: ENV.fetch("DB_PASSWORD", "")
    )
  end

  # Executes a SQL query avoiding SQL injection via parameterized queries (the $1, $2 placeholders).
  # e.g., Database.query("SELECT * FROM users WHERE id = $1", [5])
  def self.query(sql, params = [])
    connection.exec_params(sql, params)
  end

  # Convenience method for queries where we only expect a single row (like finding a user by ID)
  def self.query_one(sql, params = [])
    result = query(sql, params)
    result.ntuples > 0 ? result[0] : nil
  end
end
