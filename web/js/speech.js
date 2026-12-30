// Says words with the voices already on this phone, for Good Word and Phrase Book.
let ready = [];
const voices = () => { ready = globalThis.speechSynthesis?.getVoices() ?? []; return ready; };
globalThis.speechSynthesis?.addEventListener?.('voiceschanged', voices);

/** The best voice for a language: the same region first, then any region. */
export function voiceFor(language, all) {
  const same = voice => voice.lang.replace('_', '-').toLowerCase();
  return all.find(voice => same(voice) === language.toLowerCase()) ?? all.find(voice => same(voice).startsWith(language.slice(0, 2).toLowerCase() + '-') || same(voice) === language.slice(0, 2).toLowerCase());
}

export function hush() { try { speechSynthesis.cancel(); } catch { /* Nothing was talking. */ } }

/** Reads text aloud. Says so instead when there is no voice for the language, because another one would say it wrong. */
export function say(text, language, name, app) {
  const all = voices(), voice = voiceFor(language, all);
  if (!globalThis.SpeechSynthesisUtterance || all.length && !voice) { app.toast(`This phone has no ${name} voice`); return; }
  hush();
  const line = new SpeechSynthesisUtterance(text);
  line.lang = language;
  line.rate = 0.85;
  if (voice) line.voice = voice;
  speechSynthesis.speak(line);
}
