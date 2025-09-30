// Initialize map (assuming near municipal airport)
const map = L.map('map').setView([37.7749, -122.4194], 12);

L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '© OpenStreetMap contributors'
}).addTo(map);

// Add markers for equipment
const roverMarker = L.marker([37.7749, -122.4194])
    .addTo(map)
    .bindPopup('Rover Location');

const cameraMarker = L.marker([37.7849, -122.4094])
    .addTo(map)
    .bindPopup('GoPro Camera Position');

// Real-time data updates
class DashboardUpdater {
    constructor() {
        this.apiEndpoint = 'API_GATEWAY_URL_PLACEHOLDER';
        this.aircraftCount = 0;
        this.init();
    }

    init() {
        this.updateStats();
        setInterval(() => this.updateStats(), 30000); // Update every 30 seconds
    }

    async updateStats() {
        try {
            const response = await fetch(`${this.apiEndpoint}/stats`);
            const data = await response.json();
            
            document.getElementById('aircraft-count').textContent = data.aircraftCount || 0;
            document.getElementById('rover-status').textContent = data.roverStatus || 'Offline';
            document.getElementById('last-detection').textContent = 
                data.lastDetection ? new Date(data.lastDetection).toLocaleTimeString() : '--:--';
            
            // Load recent detections
            this.loadDetections();
                
        } catch (error) {
            console.error('Error updating stats:', error);
            document.getElementById('rover-status').textContent = 'API Error';
        }
    }

    async loadDetections() {
        try {
            const response = await fetch(`${this.apiEndpoint}/detections`);
            const data = await response.json();
            
            data.detections.forEach(detection => {
                this.addAircraftDetection(detection.lat, detection.lon, detection.timestamp);
            });
        } catch (error) {
            console.error('Error loading detections:', error);
        }
    }

    addAircraftDetection(lat, lon, timestamp) {
        const aircraftMarker = L.marker([lat, lon], {
            icon: L.icon({
                iconUrl: 'https://cdn-icons-png.flaticon.com/32/3097/3097161.png',
                iconSize: [32, 32]
            })
        }).addTo(map)
          .bindPopup(`Aircraft detected at ${new Date(timestamp).toLocaleTimeString()}`);
        
        // Remove marker after 5 minutes
        setTimeout(() => map.removeLayer(aircraftMarker), 300000);
    }
}

const dashboard = new DashboardUpdater();