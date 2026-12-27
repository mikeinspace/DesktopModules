// Where the sun and stars are, worked out on this phone. The Mac's Sky.swift has the same rules, and a test on each side
// checks the same answers, so change both together.
import data from './skydata.js';

export const { stars, patterns, zones } = data;
const turn = Math.PI / 180;
const minute = 60_000, hour = 60 * minute;
const wrap = degrees => ((degrees % 360) + 360) % 360;

/** Days since noon UTC on January 1, 2000. */
const days = date => date.getTime() / 86_400_000 - 10_957.5;

/** The sun's right ascension and declination in degrees, good to about a hundredth of a degree. */
export function sun(date) {
  const day = days(date), mean = (357.528 + 0.9856003 * day) * turn;
  const along = (280.46 + 0.9856474 * day + 1.915 * Math.sin(mean) + 0.02 * Math.sin(2 * mean)) * turn, tilt = 23.436 * turn;
  return [wrap(Math.atan2(Math.cos(tilt) * Math.sin(along), Math.cos(along)) / turn), Math.asin(Math.sin(tilt) * Math.sin(along)) / turn];
}

/** Height above the horizon and direction from north through east, in degrees. */
export function look([ra, dec], date, [latitude, longitude]) {
  const across = (280.46062 + 360.98564737 * days(date) + longitude - ra) * turn, up = dec * turn, here = latitude * turn;
  const height = Math.asin(Math.min(1, Math.max(-1, Math.sin(here) * Math.sin(up) + Math.cos(here) * Math.cos(up) * Math.cos(across))));
  const toward = Math.atan2(-Math.cos(up) * Math.sin(across), Math.sin(up) * Math.cos(here) - Math.cos(up) * Math.cos(across) * Math.sin(here));
  return { height: height / turn, toward: wrap(toward / turn) };
}
export const sunHeight = (date, place) => look(sun(date), date, place).height;

const readers = new Map();
/** A zone's calendar date and time. */
function local(date, zone) {
  if (!readers.has(zone)) {
    readers.set(zone, new Intl.DateTimeFormat('en-US', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric', second: 'numeric' }));
  }
  const parts = Object.fromEntries(readers.get(zone).formatToParts(date).map(part => [part.type, Number(part.value)]));
  return Date.UTC(parts.year, parts.month - 1, parts.day, parts.hour, parts.minute, parts.second);
}
/** How far a zone's clocks are ahead of UTC, in minutes. */
export const ahead = (date, zone) => Math.round((local(date, zone) - date.getTime()) / minute);

/** Noon on the zone's calendar day. */
export function noon(date, zone) {
  const guess = Math.floor(local(date, zone) / (24 * hour)) * 24 * hour + 12 * hour;
  return new Date(guess - ahead(new Date(guess - ahead(date, zone) * minute), zone) * minute);
}

/** When the sun passes a height on that day, going up or down. Null on days when it doesn't. */
export function passes(height, rising, date, { spot, zone }) {
  const start = noon(date, zone).getTime() - 12 * hour, step = 10 * minute;
  const above = time => sunHeight(new Date(time), spot) > height;
  for (let time = start; time < start + 24 * hour; time += step) {
    if (above(time) === rising || above(time + step) !== rising) continue;
    let low = time, high = time + step;
    while (high - low > 1000) { const middle = (low + high) / 2; if (above(middle) === rising) high = middle; else low = middle; }
    return new Date(high);
  }
  return null;
}

/** The edge of the sun shows a little before its middle, and air bends its light. */
export const horizon = -0.833;
export const sunTimes = (date, place) => ({ rise: passes(horizon, true, date, place), golden: passes(6, false, date, place), set: passes(horizon, false, date, place) });

const shades = [[-18, [13, 22, 54], [22, 34, 78]], [-8, [36, 30, 84], [110, 44, 96]], [-1, [58, 44, 120], [176, 62, 50]], [8, [40, 84, 156], [178, 80, 30]], [15, [34, 92, 166], [118, 84, 120]], [27, [22, 100, 176], [30, 110, 180]]];
/** The sky's top and bottom colors for a height of the sun. */
export function shade(height) {
  const next = Math.max(1, shades.findIndex(([at]) => at >= height)), to = height > 27 ? shades.at(-1) : shades[next], from = height > 27 ? to : shades[next - 1];
  const part = to === from ? 0 : Math.min(1, Math.max(0, (height - from[0]) / (to[0] - from[0])));
  return [1, 2].map(end => from[end].map((value, i) => Math.round(value + (to[end][i] - value) * part)));
}

/** Six in the evening of the night to show. Before six in the morning that is the evening before. */
export function evening(date, zone) {
  const day = noon(date, zone);
  return new Date(day.getTime() + 6 * hour - (date.getTime() < day.getTime() - 6 * hour ? 24 * hour : 0));
}
/** Hours after six to start from: now during the night, and nine o'clock during the day. */
export function startingHour(date, zone) {
  const hours = (date - evening(date, zone)) / hour;
  return hours >= 0 && hours <= 12 ? hours : 3;
}

/** A place on a round map seen from below, so east is on the left. The edge is the horizon, one unit from the middle. */
export function flat({ height, toward }) {
  const out = (90 - height) / 90;
  return [-out * Math.sin(toward * turn), -out * Math.cos(toward * turn)];
}
/** Where every star is, and the patterns that are wholly up. */
export function starMap(date, place) {
  const seen = stars.map(star => look(star, date, place));
  const up = patterns.filter(({ lines }) => lines.flat().every(star => seen[star].height > 3));
  return { seen, up };
}
/** The middle of a pattern on the map. */
export function middle({ lines }, seen) {
  const corners = [...new Set(lines.flat())].map(star => flat(seen[star]));
  return [0, 1].map(axis => corners.reduce((sum, corner) => sum + corner[axis], 0) / corners.length);
}
export function whereabouts([x, y]) {
  const height = 90 - Math.hypot(x, y) * 90;
  if (height > 70) return 'Almost overhead';
  const side = ['north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest'][Math.round(wrap(Math.atan2(-x, -y) / turn) / 45) % 8];
  return `${height > 45 ? 'High' : height > 22 ? 'Midway' : 'Low'}, ${side}`;
}
