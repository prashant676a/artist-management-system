-- Default super_admin: admin@example.com / password123
-- BCrypt hash generated for 'password123'
INSERT INTO users (first_name, last_name, email, password, role)
VALUES ('Admin', 'User', 'admin@example.com',
        '$2a$12$Srte7JJqxOO2mSZIrnYPl.kTybAjI4I2cS8qdkEH8IQDk0vQaU8Gm',
        'super_admin')
ON CONFLICT (email) DO NOTHING;
