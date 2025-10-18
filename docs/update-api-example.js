// Simple Node.js API server for AppVolume updates
// This is an example implementation for the update checking API

const express = require('express');
const app = express();
const port = 3000;

// Middleware
app.use(express.json());

// Update information endpoint
app.get('/updates/latest', (req, res) => {
    const userAgent = req.get('User-Agent');
    console.log('Update check from:', userAgent);
    
    // Current latest version
    const latestUpdate = {
        version: "1.1.0",
        downloadURL: "https://releases.appvolume.com/AppVolume-1.1.0.pkg",
        releaseNotes: `• Исправлены ошибки стабильности
• Улучшена производительность аудиообработки
• Добавлена поддержка новых аудиоустройств
• Оптимизировано использование памяти
• Исправлены проблемы с переключением устройств`,
        minimumOSVersion: "13.0",
        fileSize: 15728640, // ~15MB
        checksum: "sha256:a1b2c3d4e5f6789012345678901234567890abcdef1234567890abcdef123456",
        releaseDate: "2024-12-15T10:00:00Z"
    };
    
    // Check if client version is older than latest
    const clientVersion = extractVersionFromUserAgent(userAgent);
    if (isVersionOlder(clientVersion, latestUpdate.version)) {
        res.json(latestUpdate);
    } else {
        res.status(204).send(); // No update available
    }
});

// Analytics endpoint for tracking update events
app.post('/analytics', (req, res) => {
    const { event, version, osVersion, timestamp } = req.body;
    
    console.log('Analytics event:', {
        event,
        version,
        osVersion,
        timestamp: new Date(timestamp * 1000).toISOString()
    });
    
    // Here you would typically save to a database
    // For now, just log it
    
    res.status(200).send('OK');
});

// Health check endpoint
app.get('/health', (req, res) => {
    res.json({
        status: 'healthy',
        timestamp: new Date().toISOString(),
        version: '1.0.0'
    });
});

// Helper functions
function extractVersionFromUserAgent(userAgent) {
    const match = userAgent.match(/AppVolume\/(\d+\.\d+\.\d+)/);
    return match ? match[1] : '1.0.0';
}

function isVersionOlder(current, latest) {
    const currentParts = current.split('.').map(Number);
    const latestParts = latest.split('.').map(Number);
    
    for (let i = 0; i < Math.max(currentParts.length, latestParts.length); i++) {
        const currentPart = currentParts[i] || 0;
        const latestPart = latestParts[i] || 0;
        
        if (currentPart < latestPart) return true;
        if (currentPart > latestPart) return false;
    }
    
    return false; // Versions are equal
}

// Start server
app.listen(port, () => {
    console.log(`AppVolume Update API server running on port ${port}`);
    console.log(`Update check endpoint: http://localhost:${port}/updates/latest`);
    console.log(`Analytics endpoint: http://localhost:${port}/analytics`);
    console.log(`Health check: http://localhost:${port}/health`);
});

// Example usage:
// curl -H "User-Agent: AppVolume/1.0.0" http://localhost:3000/updates/latest
