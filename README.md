# Artist Management System

A simple admin panel to manage records of artists and their song collections.
Built with pure Ruby (no frameworks), WEBrick, ERB templates, and PostgreSQL.

## Requirements

- Ruby 3.x
- PostgreSQL 14+
- Bundler

## Setup

```bash
# Install dependencies
bundle install

# Create the database and load schema
createdb artist_management
psql -d artist_management -f db/schema.sql

# Optionally seed a super_admin user
psql -d artist_management -f db/seed.sql

# Start the server
ruby server.rb
```

The server starts at **http://localhost:3000**.

A default super_admin account is created by the seed:
- Email: `admin@example.com`
- Password: `password123`

## Features

- User registration and login with bcrypt password hashing
- Role-based access control (super_admin, artist_manager, artist)
- User CRUD with pagination (super_admin)
- Artist CRUD with pagination and CSV import/export (artist_manager)
- Song CRUD per artist (artist)
- Server-side validation and CSRF protection
- All database queries use raw parameterized SQL (no ORM)
