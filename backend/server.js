// Load environment variables first
if (process.env.NODE_ENV !== 'production') {
    require('dotenv').config();
}

const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');

const app = express();

// Environment variables with defaults
const PORT = process.env.PORT || 3001;
const HOST = '0.0.0.0';
const DATA_FILE = process.env.DATA_FILE || path.join(__dirname, 'data', 'messages.json');
const NODE_ENV = process.env.NODE_ENV || 'development';
const LOG_LEVEL = process.env.LOG_LEVEL || 'info';
const CORS_ORIGINS = process.env.CORS_ORIGINS ? process.env.CORS_ORIGINS.split(',') : ['http://localhost:3000'];
const AUTO_DELETE_HOURS = parseInt(process.env.AUTO_DELETE_HOURS) || 24;

// Enhanced logging (fixed level filtering)
const LOG_LEVELS = { error: 0, warn: 1, info: 2, debug: 3 };
function log(level, message) {
    const timestamp = new Date().toISOString();
    const threshold = LOG_LEVELS[LOG_LEVEL] !== undefined ? LOG_LEVELS[LOG_LEVEL] : LOG_LEVELS.info;
    const current = LOG_LEVELS[level] !== undefined ? LOG_LEVELS[level] : LOG_LEVELS.info;
    if (level === 'error' || current <= threshold) {
        console.log(`[${timestamp}] ${level.toUpperCase()}: ${message}`);
    }
}

// Ensure data directory and file exist with proper error handling
function ensureDataDirectory() {
    try {
        const dataDir = path.dirname(DATA_FILE);

        log('info', `Setting up data directory: ${dataDir}`);
        log('info', `Data file: ${DATA_FILE}`);

        if (!fs.existsSync(dataDir)) {
            log('info', `Creating data directory: ${dataDir}`);
            fs.mkdirSync(dataDir, { recursive: true });
            log('info', 'Data directory created successfully');
        } else {
            log('info', 'Data directory already exists');
        }

        try {
            const stats = fs.statSync(dataDir);
            log('info', `Directory permissions: ${stats.mode.toString(8)}`);
            log('info', `Directory owner: ${stats.uid}:${stats.gid}`);
        } catch (error) {
            log('warn', `Could not check directory stats: ${error.message}`);
        }

        if (!fs.existsSync(DATA_FILE)) {
            log('info', `Creating initial data file: ${DATA_FILE}`);
            fs.writeFileSync(DATA_FILE, JSON.stringify([]));
            log('info', 'Data file created successfully');
        } else {
            log('info', 'Data file already exists');
        }

        fs.accessSync(dataDir, fs.constants.R_OK | fs.constants.W_OK);
        log('info', 'Data directory is readable and writable');

        fs.accessSync(DATA_FILE, fs.constants.R_OK | fs.constants.W_OK);
        log('info', 'Data file is readable and writable');

    } catch (error) {
        log('error', `CRITICAL: Failed to setup data directory: ${error.message}`);
        log('error', `Error details: ${error.code} - ${error.syscall}`);
        log('error', `Path: ${DATA_FILE}`);
        log('error', `Current working directory: ${process.cwd()}`);
        log('error', `User ID: ${process.getuid ? process.getuid() : 'N/A'}`);
        log('error', `Group ID: ${process.getgid ? process.getgid() : 'N/A'}`);
        log('warn', 'Server will start but data operations may fail');
    }
}

// CORS configuration
const corsOptions = {
    origin: function (origin, callback) {
        if (!origin) return callback(null, true);
        if (NODE_ENV === 'development') return callback(null, true);
        if (CORS_ORIGINS.includes('*') || CORS_ORIGINS.includes(origin)) {
            callback(null, true);
        } else {
            console.log(`CORS blocked: ${origin} not in ${CORS_ORIGINS.join(', ')}`);
            callback(new Error('Not allowed by CORS'));
        }
    },
    credentials: true
};

// Middleware
app.use(cors(corsOptions));
app.use(express.json());

app.use((req, res, next) => {
    log('debug', `${req.method} ${req.path}`);
    next();
});

ensureDataDirectory();

function readMessages() {
    try {
        const data = fs.readFileSync(DATA_FILE, 'utf8');
        return JSON.parse(data);
    } catch (error) {
        log('error', `Error reading messages: ${error.message}`);
        return [];
    }
}

function writeMessages(messages) {
    try {
        fs.writeFileSync(DATA_FILE, JSON.stringify(messages, null, 2));
        return true;
    } catch (error) {
        log('error', `Error writing messages: ${error.message}`);
        log('error', `Write error details: ${error.code} - ${error.syscall}`);
        return false;
    }
}

// Auto-deletion timer
let autoDeleteTimer = null;
let currentAutoDeleteHours = AUTO_DELETE_HOURS;

function startAutoDeleteTimer(hours = AUTO_DELETE_HOURS) {
    currentAutoDeleteHours = hours;

    if (autoDeleteTimer) {
        clearInterval(autoDeleteTimer);
    }

    const intervalMs = hours * 60 * 60 * 1000;

    autoDeleteTimer = setInterval(() => {
        const messages = readMessages();
        if (messages.length > 0) {
            const cutoffTime = new Date(Date.now() - intervalMs);
            const filteredMessages = messages.filter(msg => new Date(msg.timestamp) >= cutoffTime);
            if (writeMessages(filteredMessages)) {
                const deletedCount = messages.length - filteredMessages.length;
                if (deletedCount > 0) {
                    log('info', `Auto-deleted ${deletedCount} messages older than ${hours} hours`);
                }
            }
        }
    }, intervalMs);

    log('info', `Auto-deletion timer started: deleting messages older than ${hours} hours`);
}

startAutoDeleteTimer();

// ============================================================
// Routes
// IMPORTANT: literal paths (/messages/older-than, /messages/auto-delete)
// MUST be registered BEFORE /messages/:id, otherwise Express matches
// :id first and returns 404 "Message not found".
// ============================================================

app.get('/messages', (req, res) => {
    const messages = readMessages();
    res.json(messages);
});

app.post('/messages', (req, res) => {
    const { text } = req.body;
    if (!text || text.trim() === '') {
        return res.status(400).json({ error: 'Message text is required' });
    }

    const messages = readMessages();
    const newMessage = {
        id: Date.now().toString(),
        text: text.trim(),
        timestamp: new Date().toISOString()
    };

    messages.push(newMessage);

    if (writeMessages(messages)) {
        log('info', `New message added: ${text.substring(0, 50)}...`);
        res.status(201).json(newMessage);
    } else {
        log('error', 'Failed to save message');
        res.status(500).json({ error: 'Failed to save message' });
    }
});

// --- Literal DELETE path MUST come before /messages/:id ---
app.delete('/messages/older-than', (req, res) => {
    const { hours } = req.body;
    if (!hours || isNaN(hours) || hours < 0) {
        return res.status(400).json({ error: 'Valid hours parameter is required' });
    }

    const messages = readMessages();
    const cutoffTime = new Date(Date.now() - (hours * 60 * 60 * 1000));
    const filteredMessages = messages.filter(msg => new Date(msg.timestamp) >= cutoffTime);

    if (writeMessages(filteredMessages)) {
        const deletedCount = messages.length - filteredMessages.length;
        log('info', `Deleted ${deletedCount} messages older than ${hours} hours`);
        res.json({
            message: `Messages older than ${hours} hours deleted successfully`,
            deletedCount: deletedCount
        });
    } else {
        log('error', `Failed to delete messages older than ${hours} hours`);
        res.status(500).json({ error: 'Failed to delete old messages' });
    }
});

// --- Parameterized DELETE comes after all literal /messages/* paths ---
app.delete('/messages/:id', (req, res) => {
    const messageId = req.params.id;
    const messages = readMessages();

    const initialLength = messages.length;
    const filteredMessages = messages.filter(msg => msg.id !== messageId);

    if (filteredMessages.length === initialLength) {
        return res.status(404).json({ error: 'Message not found' });
    }

    if (writeMessages(filteredMessages)) {
        log('info', `Message ${messageId} deleted`);
        res.json({ message: 'Message deleted successfully', deletedCount: 1 });
    } else {
        log('error', `Failed to delete message ${messageId}`);
        res.status(500).json({ error: 'Failed to delete message' });
    }
});

app.delete('/messages', (req, res) => {
    if (writeMessages([])) {
        log('info', 'All messages deleted');
        res.json({ message: 'All messages deleted successfully' });
    } else {
        log('error', 'Failed to delete all messages');
        res.status(500).json({ error: 'Failed to delete messages' });
    }
});

app.post('/messages/auto-delete', (req, res) => {
    const { hours } = req.body;
    if (!hours || isNaN(hours) || hours < 0) {
        return res.status(400).json({ error: 'Valid hours parameter is required' });
    }

    startAutoDeleteTimer(hours);
    log('info', `Auto-deletion timer set to ${hours} hours`);
    res.json({
        message: `Auto-deletion timer set to ${hours} hours`,
        hours: hours
    });
});

app.get('/messages/auto-delete', (req, res) => {
    res.json({
        autoDeleteEnabled: true,
        currentSetting: `${currentAutoDeleteHours} hours`,
        configurable: true
    });
});

app.get('/health', (req, res) => {
    res.json({
        status: 'OK',
        timestamp: new Date().toISOString(),
        environment: NODE_ENV,
        service: 'backend'
    });
});

app.get('/info', (req, res) => {
    res.json({
        service: 'Simple Node.js Demo Backend',
        version: '1.0.0',
        environment: NODE_ENV,
        port: PORT,
        dataFile: DATA_FILE,
        autoDeleteHours: AUTO_DELETE_HOURS,
        currentAutoDeleteHours: currentAutoDeleteHours,
        corsOrigins: CORS_ORIGINS
    });
});

app.get('/load-test', (req, res) => {
    const iterations = 500000;
    let result = 0;

    log('info', `Starting CPU load test with ${iterations} iterations`);
    for (let i = 0; i < iterations; i++) {
        result += Math.sqrt(i) * Math.sin(i);
    }
    log('info', `CPU load test completed: ${iterations} iterations`);

    res.json({
        status: 'CPU load test completed',
        iterations: iterations,
        result: result
    });
});

// ERROR HANDLER - MUST BE LAST
app.use((err, req, res, next) => {
    log('error', `Unhandled error: ${err.message}`);
    res.status(500).json({
        error: 'Internal server error',
        message: NODE_ENV === 'development' ? err.message : 'Something went wrong'
    });
});

// 404 HANDLER - MUST BE AFTER ALL ROUTES
app.use((req, res) => {
    res.status(404).json({
        error: 'Route not found',
        path: req.originalUrl,
        method: req.method
    });
});

// START THE SERVER
app.listen(PORT, HOST, () => {
    log('info', `Backend server running on http://${HOST}:${PORT}`);
    log('info', `Environment: ${NODE_ENV}`);
    log('info', `Data file: ${DATA_FILE}`);
    log('info', `Auto-deletion: ${AUTO_DELETE_HOURS} hours`);
    log('info', `CORS origins: ${CORS_ORIGINS.join(', ')}`);
});