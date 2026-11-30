// Load environment variables first
if (process.env.NODE_ENV !== 'production') {
    require('dotenv').config();
}

const express = require('express');
const cors = require('cors');
const { MongoClient, ObjectId } = require('mongodb');

const app = express();

// Environment variables
const PORT = process.env.PORT || 3001;
const HOST = '0.0.0.0';
const NODE_ENV = process.env.NODE_ENV || 'development';
const LOG_LEVEL = process.env.LOG_LEVEL || 'info';
const CORS_ORIGINS = process.env.CORS_ORIGINS ? process.env.CORS_ORIGINS.split(',') : ['http://localhost:3000'];
const AUTO_DELETE_HOURS = parseInt(process.env.AUTO_DELETE_HOURS) || 24;

// Smart fallback for MongoDB connection
const isKubernetes = process.env.KUBERNETES_SERVICE_HOST !== undefined;
const DEFAULT_MONGO_URI = isKubernetes ? 'mongodb://mongo:27017/messagesdb' : 'mongodb://localhost:27017/messagesdb';
const MONGO_URI = process.env.MONGO_URI || DEFAULT_MONGO_URI;

// Logger
const LOG_LEVELS = { error: 0, warn: 1, info: 2, debug: 3 };
function log(level, message) {
    const timestamp = new Date().toISOString();
    const threshold = LOG_LEVELS[LOG_LEVEL] || LOG_LEVELS.info;
    const current = LOG_LEVELS[level] || LOG_LEVELS.info;
    if (level === 'error' || current <= threshold) {
        console.log(`[${timestamp}] ${level.toUpperCase()}: ${message}`);
    }
}

// CORS
const corsOptions = {
    origin: (origin, callback) => {
        if (!origin || NODE_ENV === 'development') return callback(null, true);
        if (CORS_ORIGINS.includes('*') || CORS_ORIGINS.includes(origin)) callback(null, true);
        else callback(new Error('Not allowed by CORS'));
    },
    credentials: true
};

app.use(cors(corsOptions));
app.use(express.json());

// Database Connection
let db, messagesCollection;

async function connectToDatabase() {
    try {
        const client = new MongoClient(MONGO_URI);
        await client.connect();
        db = client.db();
        messagesCollection = db.collection('messages');
        log('info', 'Connected to MongoDB successfully');
    } catch (error) {
        log('error', `Failed to connect to MongoDB: ${error.message}`);
        process.exit(1);
    }
}

// Auto-deletion timer
let autoDeleteTimer = null;
let currentAutoDeleteHours = AUTO_DELETE_HOURS;

function startAutoDeleteTimer(hours = AUTO_DELETE_HOURS) {
    currentAutoDeleteHours = hours;
    if (autoDeleteTimer) clearInterval(autoDeleteTimer);

    const intervalMs = hours * 60 * 60 * 1000;

    autoDeleteTimer = setInterval(async () => {
        try {
            const cutoffTime = new Date(Date.now() - intervalMs);
            const result = await messagesCollection.deleteMany({ timestamp: { $lt: cutoffTime } });
            if (result.deletedCount > 0) {
                log('info', `Auto-deleted ${result.deletedCount} messages older than ${hours} hours`);
            }
        } catch (error) {
            log('error', `Auto-delete failed: ${error.message}`);
        }
    }, intervalMs);

    log('info', `Auto-deletion timer started: deleting messages older than ${hours} hours`);
}

// ============================================================
// Routes
// ============================================================

app.get('/messages', async (req, res) => {
    try {
        const messages = await messagesCollection.find().sort({ timestamp: -1 }).toArray();
        // Normalize _id → id so the frontend always has a stable identifier
        const normalized = messages.map(m => ({
            id: m._id.toString(),
            text: m.text,
            timestamp: m.timestamp
        }));
        res.json(normalized);
    } catch (error) {
        res.status(500).json({ error: 'Failed to fetch messages' });
    }
});

app.post('/messages', async (req, res) => {
    const { text } = req.body;
    if (!text || text.trim() === '') {
        return res.status(400).json({ error: 'Message text is required' });
    }
    try {
        const newMessage = { text: text.trim(), timestamp: new Date() };
        const result = await messagesCollection.insertOne(newMessage);
        res.status(201).json({
            id: result.insertedId.toString(),
            text: newMessage.text,
            timestamp: newMessage.timestamp
        });
    } catch (error) {
        res.status(500).json({ error: 'Failed to save message' });
    }
});

app.delete('/messages/older-than', async (req, res) => {
    const { hours } = req.body;
    if (!hours || isNaN(hours) || hours < 0) {
        return res.status(400).json({ error: 'Valid hours parameter is required' });
    }
    try {
        const cutoffTime = new Date(Date.now() - (hours * 60 * 60 * 1000));
        const result = await messagesCollection.deleteMany({ timestamp: { $lt: cutoffTime } });
        res.json({ message: `Messages older than ${hours} hours deleted successfully`, deletedCount: result.deletedCount });
    } catch (error) {
        res.status(500).json({ error: 'Failed to delete old messages' });
    }
});

app.delete('/messages/:id', async (req, res) => {
    try {
        // Guard against invalid ObjectId strings coming from the frontend
        if (!ObjectId.isValid(req.params.id)) {
            return res.status(400).json({ error: 'Invalid message ID format' });
        }
        const result = await messagesCollection.deleteOne({ _id: new ObjectId(req.params.id) });
        if (result.deletedCount === 0) {
            return res.status(404).json({ error: 'Message not found' });
        }
        res.json({ message: 'Message deleted successfully', deletedCount: 1 });
    } catch (error) {
        res.status(500).json({ error: 'Failed to delete message' });
    }
});

app.delete('/messages', async (req, res) => {
    try {
        await messagesCollection.deleteMany({});
        res.json({ message: 'All messages deleted successfully' });
    } catch (error) {
        res.status(500).json({ error: 'Failed to delete messages' });
    }
});

app.post('/messages/auto-delete', (req, res) => {
    const { hours } = req.body;
    if (!hours || isNaN(hours) || hours < 0) {
        return res.status(400).json({ error: 'Valid hours parameter is required' });
    }
    startAutoDeleteTimer(hours);
    res.json({ message: `Auto-deletion timer set to ${hours} hours`, hours });
});

app.get('/messages/auto-delete', (req, res) => {
    res.json({ autoDeleteEnabled: true, currentSetting: `${currentAutoDeleteHours} hours`, configurable: true });
});

app.get('/health', async (req, res) => {
    try {
        await db.command({ ping: 1 });
        res.json({ status: 'OK', timestamp: new Date().toISOString(), environment: NODE_ENV, service: 'backend' });
    } catch (error) {
        res.status(503).json({ status: 'Error', message: 'Database disconnected' });
    }
});

app.get('/load-test', (req, res) => {
    const iterations = 500000;
    let result = 0;
    for (let i = 0; i < iterations; i++) result += Math.sqrt(i) * Math.sin(i);
    res.json({ status: 'CPU load test completed', iterations, result });
});

// Start Server
connectToDatabase().then(() => {
    startAutoDeleteTimer();
    app.listen(PORT, HOST, () => {
        log('info', `Backend running on http://${HOST}:${PORT}`);
    });
});