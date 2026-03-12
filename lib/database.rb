require "pg"

module Database
  @conn = nil

  def self.connection
    @conn ||= PG.connect(
      dbname: ENV.fetch("DB_NAME", "artist_management"),
      host: ENV.fetch("DB_HOST", "/var/run/postgresql"),
      port: ENV.fetch("DB_PORT", "5432"),
      user: ENV.fetch("DB_USER", ENV["USER"]),
      password: ENV.fetch("DB_PASSWORD", "")
    )
  end

  def self.query(sql, params = [])
    connection.exec_params(sql, params)
  end

  def self.query_one(sql, params = [])
    result = query(sql, params)
    result.ntuples > 0 ? result[0] : nil
  end
end
