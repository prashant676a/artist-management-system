require_relative "base_controller"
require_relative "../database"

class SongsController < BaseController
  PER_PAGE = 10

  def index
    artist = load_artist
    return unless artist

    page = (query_params["page"] || 1).to_i
    page = 1 if page < 1
    offset = (page - 1) * PER_PAGE

    total = Database.query_one(
      "SELECT COUNT(*) AS count FROM music WHERE artist_id = $1", [params["id"]]
    )["count"].to_i
    total_pages = (total.to_f / PER_PAGE).ceil
    total_pages = 1 if total_pages < 1

    songs = Database.query(
      "SELECT id, title, album_name, genre, created_at
       FROM music WHERE artist_id = $1 ORDER BY created_at DESC LIMIT $2 OFFSET $3",
      [params["id"], PER_PAGE, offset]
    )

    render "songs/index", songs: songs, artist: artist, page: page, total_pages: total_pages
  end

  def new
    artist = load_artist
    return unless artist
    render "songs/form", song: nil, artist: artist, errors: []
  end

  def create
    require_csrf!
    artist = load_artist
    return unless artist

    p = body_params
    errors = validate_song(p)

    unless errors.empty?
      render "songs/form", song: p, artist: artist, errors: errors
      return
    end

    Database.query(
      "INSERT INTO music (artist_id, title, album_name, genre) VALUES ($1, $2, $3, $4)",
      [params["id"], p["title"].strip, nullable(p["album_name"]), nullable(p["genre"])]
    )

    redirect "/artists/#{params["id"]}/songs", {type: "success", message: "Song created successfully."}
  end

  def edit
    artist = load_artist
    return unless artist

    song = Database.query_one(
      "SELECT * FROM music WHERE id = $1 AND artist_id = $2", [params["sid"], params["id"]]
    )
    unless song
      redirect "/artists/#{params["id"]}/songs", {type: "error", message: "Song not found."}
      return
    end

    render "songs/form", song: song, artist: artist, errors: []
  end

  def update
    require_csrf!
    artist = load_artist
    return unless artist

    p = body_params
    errors = validate_song(p)

    unless errors.empty?
      p["id"] = params["sid"]
      render "songs/form", song: p, artist: artist, errors: errors
      return
    end

    Database.query(
      "UPDATE music SET title = $1, album_name = $2, genre = $3, updated_at = CURRENT_TIMESTAMP
       WHERE id = $4 AND artist_id = $5",
      [p["title"].strip, nullable(p["album_name"]), nullable(p["genre"]), params["sid"], params["id"]]
    )

    redirect "/artists/#{params["id"]}/songs", {type: "success", message: "Song updated successfully."}
  end

  def delete
    require_csrf!
    Database.query("DELETE FROM music WHERE id = $1 AND artist_id = $2", [params["sid"], params["id"]])
    redirect "/artists/#{params["id"]}/songs", {type: "success", message: "Song deleted."}
  end

  private

  def load_artist
    artist = Database.query_one("SELECT * FROM artists WHERE id = $1", [params["id"]])
    unless artist
      redirect "/artists", {type: "error", message: "Artist not found."}
      return nil
    end
    artist
  end

  def nullable(val)
    val.to_s.strip.empty? ? nil : val.strip
  end

  def validate_song(p)
    errors = []
    errors << "Title is required." if p["title"].to_s.strip.empty?
    if !p["genre"].to_s.strip.empty? && !%w[rnb country classic rock jazz].include?(p["genre"].strip)
      errors << "Invalid genre."
    end
    errors
  end
end
