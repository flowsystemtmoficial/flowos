const route = [
  { lat: -3.487841, lng: -39.581497 },
  { lat: -3.487841, lng: -39.576997 },
  { lat: -3.492331, lng: -39.576997 },
  { lat: -3.492331, lng: -39.581497 }
];

let currentWaypointIndex = 0;
let currentLat = route[0].lat;
let currentLng = route[0].lng;
let currentHeading = 90.0; // graus
let currentSpeed = 0.0; // km/h
let isStoppedAtTrafficLight = false;

function calculateBearingAndDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3;
  const rad = Math.PI / 180;
  const dLat = (lat2 - lat1) * rad;
  const dLon = (lon2 - lon1) * rad;
  const a = Math.sin(dLat/2) * Math.sin(dLat/2) +
            Math.cos(lat1 * rad) * Math.cos(lat2 * rad) *
            Math.sin(dLon/2) * Math.sin(dLon/2);
  const distance = R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
  const y = Math.sin(dLon) * Math.cos(lat2 * rad);
  const x = Math.cos(lat1 * rad) * Math.sin(lat2 * rad) - Math.sin(lat1 * rad) * Math.cos(lat2 * rad) * Math.cos(dLon);
  const bearing = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360;
  return { distance, bearing };
}

for (let i = 0; i < 50; i++) {
  if (isStoppedAtTrafficLight) {
     console.log("Stopped");
     continue;
  }
  const targetPoint = route[(currentWaypointIndex + 1) % route.length];
  const { distance, bearing } = calculateBearingAndDistance(currentLat, currentLng, targetPoint.lat, targetPoint.lng);
  currentHeading = bearing;

  if (distance < 20) {
    currentWaypointIndex = (currentWaypointIndex + 1) % route.length;
    // skip random stop for test
  } else {
    currentSpeed = Math.min(currentSpeed + 5, 40.0);
    const distanceKm = currentSpeed / 3600;
    const headingRad = currentHeading * (Math.PI / 180);
    const latDelta = (distanceKm * Math.cos(headingRad)) / 111.32;
    const lngDelta = (distanceKm * Math.sin(headingRad)) / (111.32 * Math.cos(currentLat * Math.PI / 180));
    
    currentLat += latDelta;
    currentLng += lngDelta;
  }
  console.log(`Pos: ${currentLat.toFixed(6)}, ${currentLng.toFixed(6)} | Tgt: ${targetPoint.lat}, ${targetPoint.lng} | Dist: ${distance.toFixed(1)} | Brg: ${bearing.toFixed(1)}`);
}
