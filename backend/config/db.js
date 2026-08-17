const mysql = require("mysql2");
const path = require("path");
const fs = require("fs");

// Manual .env file loader (no dotenv package needed!)
// Priority: .env (local development) > node.js.env (Hostinger production)
const hostingerEnvPath = path.join(__dirname, '..', 'node.js.env');
const standardEnvPath = path.join(__dirname, '..', '.env');

// Function to manually load .env file
function loadEnvFile(filePath) {
  if (fs.existsSync(filePath)) {
    const envContent = fs.readFileSync(filePath, 'utf8');
    const lines = envContent.split('\n');
    
    lines.forEach(line => {
      line = line.trim();
      // Skip empty lines and comments
      if (!line || line.startsWith('#')) return;
      
      // Parse KEY=VALUE
      const match = line.match(/^([^=]+)=(.*)$/);
      if (match) {
        const key = match[1].trim();
        const value = match[2].trim();
        // Only set if not already in environment
        if (!process.env[key]) {
          process.env[key] = value;
        }
      }
    });
    return true;
  }
  return false;
}

// Load environment variables
if (loadEnvFile(standardEnvPath)) {
  console.log("✅ Using local .env file for development");
} else if (loadEnvFile(hostingerEnvPath)) {
  console.log("✅ Using node.js.env file for production");
}

// Environment-based database configuration
// For local development: Create .env file with local credentials
// For production: Set environment variables on hosting platform
const dbConfig = {
    host: process.env.DB_HOST,
    port: process.env.DB_PORT || 3306,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
    dateStrings: true,   // return DATETIME/TIMESTAMP as raw strings (no timezone conversion)
    timezone: process.env.DB_TIMEZONE || "+08:00",   // Malaysia timezone (UTC+8)
    waitForConnections: true,
    connectionLimit: 10, // Maximum number of connections in the pool
    queueLimit: 0,       // Unlimited queue for connection requests
    enableKeepAlive: true,
    keepAliveInitialDelay: 0,
};

// Use connection pool instead of single connection for better reliability
// Connection pools automatically handle reconnections and connection management
const pool = mysql.createPool(dbConfig);

// Log environment (without sensitive data)
const isProduction = process.env.NODE_ENV === "production";
console.log(`🌍 Environment: ${isProduction ? "PRODUCTION" : "DEVELOPMENT"}`);
console.log(`📊 Database: ${dbConfig.database} @ ${dbConfig.host}`);

// Test the connection
pool.getConnection((err, connection) => {
    if (err) {
        console.error("❌ Database connection failed:", err.message);
        console.error("❌ Error code:", err.code);
        console.error("❌ Check if:");
        console.error("   - MySQL server is running");
        console.error(`   - Database '${dbConfig.database}' exists`);
        console.error(`   - User '${dbConfig.user}' has access`);
        console.error("   - Password is correct");
        console.error("   - Environment variables are set correctly");
        if (connection) connection.release(); // Release the connection back to the pool
    } else {
        console.log(`✅ Connected to MySQL Database: ${dbConfig.database}`);
        console.log("✅ Database connection pool ready");
        connection.release(); // Release the connection back to the pool
    }
});

// Handle pool errors
pool.on('error', (err) => {
    console.error("❌ Database pool error:", err);
    if (err.code === 'PROTOCOL_CONNECTION_LOST') {
        console.error("❌ Database connection was lost. Pool will automatically reconnect.");
    } else if (err.code === 'ECONNREFUSED') {
        console.error("❌ Database connection refused. Is MySQL running?");
    }
});

// Export the pool with promise support (for async/await)
// This maintains backward compatibility with existing code that uses db.promise().query()
const db = {
    promise: () => pool.promise(),
    query: pool.query.bind(pool),
    getConnection: pool.getConnection.bind(pool),
    end: pool.end.bind(pool),
};

module.exports = db;
