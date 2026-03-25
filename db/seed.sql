-- All seeded accounts use password: password123
-- BCrypt hash below is for 'password123' (same hash reused for convenience in local dev)
-- Default super_admin
INSERT INTO users (first_name, last_name, email, password, role)
VALUES ('Admin', 'User', 'admin@example.com',
        '$2a$12$Srte7JJqxOO2mSZIrnYPl.kTybAjI4I2cS8qdkEH8IQDk0vQaU8Gm',
        'super_admin')
ON CONFLICT (email) DO NOTHING;

-- Artist manager (for artist CRUD + CSV flows)
INSERT INTO users (first_name, last_name, email, password, role)
VALUES ('Alex', 'Manager', 'manager@example.com',
        '$2a$12$Srte7JJqxOO2mSZIrnYPl.kTybAjI4I2cS8qdkEH8IQDk0vQaU8Gm',
        'artist_manager')
ON CONFLICT (email) DO NOTHING;

-- Artist (for song CRUD under an artist)
INSERT INTO users (first_name, last_name, email, password, role)
VALUES ('Jamie', 'Artist', 'artist@example.com',
        '$2a$12$Srte7JJqxOO2mSZIrnYPl.kTybAjI4I2cS8qdkEH8IQDk0vQaU8Gm',
        'artist')
ON CONFLICT (email) DO NOTHING;

-- Eleven demo artists so the artists list shows 2 pages at PER_PAGE=10 (same for users/songs if you add enough rows there)
INSERT INTO artists (name, no_of_albums_released)
SELECT 'Seed Artist ' || n, 0
FROM generate_series(1, 11) AS n
WHERE NOT EXISTS (SELECT 1 FROM artists WHERE name LIKE 'Seed Artist %');
