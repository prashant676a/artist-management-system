require "securerandom"

class SessionStore
  COOKIE_NAME = "session_id"

  def initialize
    @store = {}
  end

  def create
    id = SecureRandom.hex(32)
    @store[id] = {}
    id
  end

  def get(id)
    @store[id]
  end

  def destroy(id)
    @store.delete(id)
  end

  def session_id_from_cookies(cookie_header)
    return nil unless cookie_header
    cookies = cookie_header.split(";").map(&:strip)
    pair = cookies.find { |c| c.start_with?("#{COOKIE_NAME}=") }
    pair&.split("=", 2)&.last
  end
end
