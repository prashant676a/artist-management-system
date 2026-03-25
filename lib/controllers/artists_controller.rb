require "csv"
require_relative "base_controller"
require_relative "../database"

class ArtistsController < BaseController
  PER_PAGE = 10

  def index
    page = (query_params["page"] || 1).to_i
    page = 1 if page < 1
    offset = (page - 1) * PER_PAGE

    total = Database.query_one("SELECT COUNT(*) AS count FROM artists")["count"].to_i
    total_pages = (total.to_f / PER_PAGE).ceil
    total_pages = 1 if total_pages < 1

    # Fetch the data for the current page
    # We dynamically calculate the number of albums by combining the manually entered count
    # with the actual distinct album names in the music table.
    artists = Database.query(
      "SELECT a.id, a.name, a.dob, a.gender, a.address, a.first_release_year,
              GREATEST(COALESCE(a.no_of_albums_released, 0), (SELECT COUNT(DISTINCT NULLIF(TRIM(album_name), '')) FROM music WHERE artist_id = a.id))::int AS no_of_albums_released,
              a.created_at
       FROM artists a ORDER BY a.created_at DESC LIMIT $1 OFFSET $2",
      [PER_PAGE, offset]
    )

    render "artists/index", artists: artists, page: page, total_pages: total_pages
  end

  def new
    render "artists/form", artist: nil, errors: []
  end

  def create
    require_csrf!
    p = body_params
    errors = validate_artist(p)

    unless errors.empty?
      render "artists/form", artist: p, errors: errors
      return
    end

    Database.query(
      "INSERT INTO artists (name, dob, gender, address, first_release_year, no_of_albums_released)
       VALUES ($1, $2, $3, $4, $5, $6)",
      [
        p["name"].strip,
        nullable(p["dob"]), nullable(p["gender"]), nullable(p["address"]),
        nullable_int(p["first_release_year"]), nullable_int(p["no_of_albums_released"])
      ]
    )

    redirect "/artists", {type: "success", message: "Artist created successfully."}
  end

  def edit
    artist = Database.query_one("SELECT * FROM artists WHERE id = $1", [params["id"]])
    unless artist
      redirect "/artists", {type: "error", message: "Artist not found."}
      return
    end
    render "artists/form", artist: artist, errors: []
  end

  def update
    require_csrf!
    p = body_params
    errors = validate_artist(p)

    unless errors.empty?
      p["id"] = params["id"]
      render "artists/form", artist: p, errors: errors
      return
    end

    Database.query(
      "UPDATE artists SET name = $1, dob = $2, gender = $3, address = $4,
       first_release_year = $5, no_of_albums_released = $6, updated_at = CURRENT_TIMESTAMP
       WHERE id = $7",
      [
        p["name"].strip,
        nullable(p["dob"]), nullable(p["gender"]), nullable(p["address"]),
        nullable_int(p["first_release_year"]), nullable_int(p["no_of_albums_released"]),
        params["id"]
      ]
    )

    redirect "/artists", {type: "success", message: "Artist updated successfully."}
  end

  def delete
    require_csrf!
    Database.query("DELETE FROM artists WHERE id = $1", [params["id"]])
    redirect "/artists", {type: "success", message: "Artist deleted."}
  end

  def export_csv
    artists = Database.query(
      "SELECT a.name, a.dob, a.gender, a.address, a.first_release_year,
              GREATEST(COALESCE(a.no_of_albums_released, 0), (SELECT COUNT(DISTINCT NULLIF(TRIM(album_name), '')) FROM music WHERE artist_id = a.id))::int AS no_of_albums_released
       FROM artists a ORDER BY a.name"
    )

    csv_data = CSV.generate do |csv|
      csv << %w[name dob gender address first_release_year no_of_albums_released]
      artists.each do |a|
        csv << [a["name"], a["dob"], a["gender"], a["address"], a["first_release_year"], a["no_of_albums_released"]]
      end
    end

    @response.status = 200
    @response["Content-Type"] = "text/csv"
    @response["Content-Disposition"] = "attachment; filename=artists.csv"
    @response.body = csv_data
  end

  def import_csv
    require_csrf!

    file = body_params["csv_file"]
    unless file.is_a?(Hash) && file[:data] && !file[:data].empty?
      redirect "/artists", {type: "error", message: "Please select a CSV file."}
      return
    end

    imported = 0
    errors = []

    begin
      CSV.parse(file[:data], headers: true) do |row|
        name = row["name"].to_s.strip
        if name.empty?
          errors << "Skipped row with empty name."
          next
        end

        Database.query(
          "INSERT INTO artists (name, dob, gender, address, first_release_year, no_of_albums_released)
           VALUES ($1, $2, $3, $4, $5, $6)",
          [
            name,
            nullable(row["dob"]), nullable(row["gender"]), nullable(row["address"]),
            nullable_int(row["first_release_year"]), nullable_int(row["no_of_albums_released"])
          ]
        )
        imported += 1
      end
    rescue CSV::MalformedCSVError => e
      redirect "/artists", {type: "error", message: "Invalid CSV format: #{e.message}"}
      return
    end

    msg = "Imported #{imported} artist(s)."
    msg += " #{errors.length} row(s) skipped." unless errors.empty?
    redirect "/artists", {type: "success", message: msg}
  end

  private

  def nullable(val)
    val.to_s.strip.empty? ? nil : val.strip
  end

  def nullable_int(val)
    val.to_s.strip.empty? ? nil : val.to_s.strip.to_i
  end

  def validate_artist(p)
    errors = []
    errors << "Name is required." if p["name"].to_s.strip.empty?
    errors << "Invalid gender." if !p["gender"].to_s.strip.empty? && !%w[m f o].include?(p["gender"].strip)
    if !p["first_release_year"].to_s.strip.empty?
      yr = p["first_release_year"].to_s.strip.to_i
      errors << "Invalid release year." if yr < 1900 || yr > Time.now.year
    end
    if !p["no_of_albums_released"].to_s.strip.empty?
      errors << "Albums released must be non-negative." if p["no_of_albums_released"].to_s.strip.to_i < 0
    end
    errors
  end
end
