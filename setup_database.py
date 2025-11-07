#!/usr/bin/env python3
"""Quick database setup script for Windows"""
import pymysql

# Connection settings
config = {
    'host': '127.0.0.1',
    'port': 3306,
    'user': 'root',
    'password': '-6uB+6(7_bHPGmGu',
}

try:
    # Connect to MySQL server
    print("Connecting to MySQL...")
    conn = pymysql.connect(**config)
    cursor = conn.cursor()
    
    # Create database
    print("Creating database ROBOPETY...")
    cursor.execute("CREATE DATABASE IF NOT EXISTS ROBOPETY")
    cursor.execute("USE ROBOPETY")
    
    # Create users table
    print("Creating users table...")
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id INT NOT NULL AUTO_INCREMENT,
            username VARCHAR(255) NOT NULL,
            password VARCHAR(255) NOT NULL,
            email VARCHAR(255) NOT NULL,
            PRIMARY KEY (id)
        )
    """)
    
    # Create robots table
    print("Creating robots table...")
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS robots (
            id INT NOT NULL AUTO_INCREMENT,
            name VARCHAR(255) NOT NULL,
            photo_url VARCHAR(255) NOT NULL,
            PRIMARY KEY (id)
        )
    """)
    
    # Create user_robots table
    print("Creating user_robots table...")
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS user_robots (
            id INT NOT NULL AUTO_INCREMENT,
            user_id INT NOT NULL,
            robot_id INT NOT NULL,
            action VARCHAR(50) NOT NULL,
            PRIMARY KEY (id),
            FOREIGN KEY (user_id) REFERENCES users(id),
            FOREIGN KEY (robot_id) REFERENCES robots(id)
        )
    """)
    
    conn.commit()
    
    # Check if robots table has data
    cursor.execute("SELECT COUNT(*) FROM robots")
    count = cursor.fetchone()[0]
    
    print(f"\n✅ Database setup complete!")
    print(f"   - Database: ROBOPETY")
    print(f"   - Tables: users, robots, user_robots")
    print(f"   - Robots in database: {count}")
    
    if count == 0:
        print("\n⚠️  Warning: robots table is empty!")
        print("   Run: python populate_robots.py (or load populate_DB.sql)")
    
    cursor.close()
    conn.close()
    
except pymysql.MySQLError as e:
    print(f"\n❌ Database error: {e}")
    print("\nMake sure Cloud SQL Proxy is running:")
    print("   .\\cloud-sql-proxy.exe csci0220group2-475616:us-central1:robo")
except Exception as e:
    print(f"\n❌ Error: {e}")





