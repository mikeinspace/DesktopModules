// How far a compass points from true north. Made from the World Magnetic Model 2025 by NOAA and the British Geological Survey, which
// is in the public domain. It is meant for 2025 to 2030, and drifts slowly out of date after that.
// Each row is a degree, order, then g, h and how much each changes in a year.
const model = [
  [1,0,-29351.8,0,12,0], [1,1,-1410.8,4545.4,9.7,-21.5], [2,0,-2556.6,0,-11.6,0], [2,1,2951.1,-3133.6,-5.2,-27.7], [2,2,1649.3,-815.1,-8,-12.1], [3,0,1361,0,-1.3,0],
  [3,1,-2404.1,-56.6,-4.2,4], [3,2,1243.8,237.5,0.4,-0.3], [3,3,453.6,-549.5,-15.6,-4.1], [4,0,895,0,-1.6,0], [4,1,799.5,278.6,-2.4,-1.1], [4,2,55.7,-133.9,-6,4.1],
  [4,3,-281.1,212,5.6,1.6], [4,4,12.1,-375.6,-7,-4.4], [5,0,-233.2,0,0.6,0], [5,1,368.9,45.4,1.4,-0.5], [5,2,187.2,220.2,0,2.2], [5,3,-138.7,-122.9,0.6,0.4],
  [5,4,-142,43,2.2,1.7], [5,5,20.9,106.1,0.9,1.9], [6,0,64.4,0,-0.2,0], [6,1,63.8,-18.4,-0.4,0.3], [6,2,76.9,16.8,0.9,-1.6], [6,3,-115.7,48.8,1.2,-0.4],
  [6,4,-40.9,-59.8,-0.9,0.9], [6,5,14.9,10.9,0.3,0.7], [6,6,-60.7,72.7,0.9,0.9], [7,0,79.5,0,-0,0], [7,1,-77,-48.9,-0.1,0.6], [7,2,-8.8,-14.4,-0.1,0.5],
  [7,3,59.3,-1,0.5,-0.8], [7,4,15.8,23.4,-0.1,0], [7,5,2.5,-7.4,-0.8,-1], [7,6,-11.1,-25.1,-0.8,0.6], [7,7,14.2,-2.3,0.8,-0.2], [8,0,23.2,0,-0.1,0],
  [8,1,10.8,7.1,0.2,-0.2], [8,2,-17.5,-12.6,0,0.5], [8,3,2,11.4,0.5,-0.4], [8,4,-21.7,-9.7,-0.1,0.4], [8,5,16.9,12.7,0.3,-0.5], [8,6,15,0.7,0.2,-0.6],
  [8,7,-16.8,-5.2,-0,0.3], [8,8,0.9,3.9,0.2,0.2], [9,0,4.6,0,-0,0], [9,1,7.8,-24.8,-0.1,-0.3], [9,2,3,12.2,0.1,0.3], [9,3,-0.2,8.3,0.3,-0.3],
  [9,4,-2.5,-3.3,-0.3,0.3], [9,5,-13.1,-5.2,0,0.2], [9,6,2.4,7.2,0.3,-0.1], [9,7,8.6,-0.6,-0.1,-0.2], [9,8,-8.7,0.8,0.1,0.4], [9,9,-12.9,10,-0.1,0.1],
  [10,0,-1.3,0,0.1,0], [10,1,-6.4,3.3,0,0], [10,2,0.2,0,0.1,-0], [10,3,2,2.4,0.1,-0.2], [10,4,-1,5.3,-0,0.1], [10,5,-0.6,-9.1,-0.3,-0.1],
  [10,6,-0.9,0.4,0,0.1], [10,7,1.5,-4.2,-0.1,0], [10,8,0.9,-3.8,-0.1,-0.1], [10,9,-2.7,0.9,-0,0.2], [10,10,-3.9,-9.1,-0,-0], [11,0,2.9,0,0,0],
  [11,1,-1.5,0,-0,-0], [11,2,-2.5,2.9,0,0.1], [11,3,2.4,-0.6,0,-0], [11,4,-0.6,0.2,0,0.1], [11,5,-0.1,0.5,-0.1,-0], [11,6,-0.6,-0.3,0,-0],
  [11,7,-0.1,-1.2,-0,0.1], [11,8,1.1,-1.7,-0.1,-0], [11,9,-1,-2.9,-0.1,0], [11,10,-0.2,-1.8,-0.1,0], [11,11,2.6,-2.3,-0.1,0], [12,0,-2,0,0,0],
  [12,1,-0.2,-1.3,0,-0], [12,2,0.3,0.7,-0,0], [12,3,1.2,1,-0,-0.1], [12,4,-1.3,-1.4,-0,0.1], [12,5,0.6,-0,-0,-0], [12,6,0.6,0.6,0.1,-0],
  [12,7,0.5,-0.1,-0,-0], [12,8,-0.1,0.8,0,0], [12,9,-0.4,0.1,0,-0], [12,10,-0.2,-1,-0.1,-0], [12,11,-1.3,0.1,-0,0], [12,12,-0.7,0.2,-0.1,-0.1],
];
const radians = Math.PI / 180;

/** Degrees to add to a magnetic heading to get a true one. Positive where a compass points east of true north. */
export function declination(latitude, longitude, date = new Date()) {
  const years = (date - Date.UTC(2025, 0, 1)) / 31_557_600_000;
  // The earth is a little flat, so a place's latitude differs slightly from its angle at the earth's center.
  const lat = Math.max(-89.9, Math.min(89.9, latitude)) * radians, east = longitude * radians;
  const a = 6378.137, b = 6356.7523142, squash = 1 - (b / a) ** 2;
  const curve = a / Math.sqrt(1 - squash * Math.sin(lat) ** 2);
  const across = curve * Math.cos(lat), up = curve * (1 - squash) * Math.sin(lat);
  const far = Math.hypot(across, up), cos = up / far, sin = across / far;
  // Schmidt's half-normalized Legendre functions and their slopes, by degree and order.
  const P = [[1]], slope = [[0]];
  for (let n = 1; n <= 12; n++) {
    P[n] = []; slope[n] = [];
    for (let m = 0; m <= n; m++) {
      if (m === n) {
        const k = n === 1 ? 1 : Math.sqrt(1 - 1 / (2 * n));
        P[n][n] = k * sin * P[n - 1][n - 1];
        slope[n][n] = k * (sin * slope[n - 1][n - 1] + cos * P[n - 1][n - 1]);
      } else {
        const k = Math.sqrt(n * n - m * m), j = Math.sqrt((n - 1) ** 2 - m * m);
        const before = m <= n - 2 ? P[n - 2][m] : 0, beforeSlope = m <= n - 2 ? slope[n - 2][m] : 0;
        P[n][m] = ((2 * n - 1) * cos * P[n - 1][m] - j * before) / k;
        slope[n][m] = ((2 * n - 1) * (cos * slope[n - 1][m] - sin * P[n - 1][m]) - j * beforeSlope) / k;
      }
    }
  }
  let north = 0, eastward = 0, down = 0;
  for (const [n, m, g, h, gYear, hYear] of model) {
    const G = g + gYear * years, H = h + hYear * years, size = (6371.2 / far) ** (n + 2);
    const along = G * Math.cos(m * east) + H * Math.sin(m * east);
    north += size * along * slope[n][m];
    eastward += size * m * (G * Math.sin(m * east) - H * Math.cos(m * east)) * P[n][m] / sin;
    down -= size * (n + 1) * along * P[n][m];
  }
  // Back from the earth's center to the ground's own level.
  const lean = lat - Math.atan2(cos, sin);
  return Math.atan2(eastward, north * Math.cos(lean) + down * Math.sin(lean)) / radians;
}
