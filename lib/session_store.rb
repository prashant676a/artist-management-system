require "securerandom"

# A very basic in-memory session store.
# Note: Since it is in-memory, all sessions are lost when the server restarts.
# In a real production app, you would use Redis or the database to store sessions.
class SessionStore
  # The name of the cookie stored in the user's browser
  COOKIE_NAME = "session_id"

  def initialize
    @store = {}
  end

  # Creates a new random 64-character session ID and initializes an empty hash for it
  def create
    id = SecureRandom.hex(32)
    @store[id] = {}
    id
  end

  # Retrieves out the session data hash (like user_id, flash messages)
  def get(id)
    @store[id]
  end

  # Deletes a session entirely (used during logout)
  def destroy(id)
    @store.delete(id)
  end

  # Parses the raw `Cookie:` HTTP header string into its individual pieces
  # and extracts the value belonging to `session_id`.
  def session_id_from_cookies(cookie_header)
    return nil unless cookie_header
    
    # Split "cookie1=value1; cookie2=value2" into an array
    cookies = cookie_header.split(";").map(&:strip)
    
    # Find the one that starts with "session_id="
    pair = cookies.find { |c| c.start_with?("#{COOKIE_NAME}=") }
    
    # Extract only the value portion
    pair&.split("=", 2)&.last
  end
end
