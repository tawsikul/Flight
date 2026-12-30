// What the cockpit says out loud. Real recordings where they exist (see CREDITS.md); the few calls a human co-pilot makes, such as
// "rotate" and "positive climb", use the voice that is built into the device.
// how each family of aircraft counts you down, in feet above the ground
const COUNT = { a: [2500, 2000, 1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10, 5], b: [1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10], c: [500] };
export function makeCalls({ audio, show }) {
  let was = {}, quiet = {}, t = 0; const once = (k, gap = 1e9) => { if (quiet[k] !== undefined && t - quiet[k] < gap) return false; quiet[k] = t; return true; };
  const speech = typeof speechSynthesis !== 'undefined' ? speechSynthesis : null; let voice = null;
  const pick = () => { if (!speech) return; const V = speech.getVoices().filter(v => /^en/i.test(v.lang)); voice = V.find(v => /daniel|arthur|male|oliver|aaron/i.test(v.name) && !/female/i.test(v.name)) || V[0] || null; }; if (speech) { pick(); speech.addEventListener && speech.addEventListener('voiceschanged', pick); }
  function human(text) { show(text); if (!speech || !audio.on || !audio.ctx) return; try { const u = new SpeechSynthesisUtterance(text); if (voice) u.voice = voice; u.lang = 'en-GB'; u.rate = 1.12; u.volume = 0.9; speech.speak(u); } catch (e) { /* no voice on this device */ } }
  const log = []; const say = (n, text) => { log.push(n); if (log.length > 40) log.shift(); audio.voice(n); if (text) show(text); };
  function reset() { was = {}; quiet = {}; }
  // k: speeds in knots, heights in feet, rates in feet a minute
  function update(k, dt) {
    t += dt; if (k.crashed) { reset(); return; } const air = k.kind === 'airliner', fam = air ? (k.airbus ? 'a' : 'b') : k.kind === 'prop' ? 'c' : '', w = was, up = !k.ground, first = w.agl === undefined;
    if (!first) {
      // ---- the take-off roll ----
      if (k.ground && k.thr > 0.55) { const at = v => w.kt < v && k.kt >= v; if (air) { const v0 = fam === 'a' ? 100 : 80; if (at(v0)) { log.push('speed'); human(v0 === 100 ? 'One hundred' : 'Eighty knots'); } if (at(k.v1)) say('av1', 'V1: you are going flying'); } if (at(k.vr) && k.kind !== 'fighter') { log.push('rotate'); human('Rotate'); } }
      if (up && !k.landing && k.vs > 250 && k.agl > 35 && k.agl < 900 && (air || k.kind === 'fighter' && k.gear) && w.rolled && once('climb')) { log.push('climb'); human(k.gear ? 'Positive climb. Gear up' : 'Positive climb'); }
      if (k.ground && k.kt > 60) w.rolled = true; if (k.ground && k.kt < 30) { if (w.rolled) { reset(); return; } }
      // ---- coming down ----
      if (up && fam && k.vs < -60) { const L = COUNT[fam]; for (const h of L) if (w.agl > h && k.agl <= h && (h > 60 || k.gear > 0.9) && once('h' + h, 40)) { const min = k.min || 200; if (h === min && air) continue; say((fam === 'a' ? 'a' : 'b') + h); break; }
        if (air && k.min) { if (fam === 'a' && w.agl > k.min + 100 && k.agl <= k.min + 100 && k.min + 100 !== 300 && once('above', 60)) say('aabove', 'Hundred above'); if (w.agl > k.min && k.agl <= k.min && once('min', 60)) say(fam + 'min', 'Minimums: land if you see the runway'); }
        if (fam === 'a' && k.agl < 22 && k.thr > 0.06 && k.gear > 0.9 && once('retard', 1.6)) say('aretard', 'Pull the power to idle'); }
      // ---- warnings: at most one at a time, the most urgent first ----
      if (up && k.kind !== 'prop' && k.agl > 25 && !k.over) { const fall = -k.vs;
        const W = k.agl < 2450 && fall > 1482 + k.agl * 1.9 ? ['pull', 'Pull up', 1.9] : k.closing ? ['terrain', 'Terrain ahead: pull up', 2.6] : k.agl < 2450 && fall > 964 + k.agl * 1.35 ? ['sink', 'You are sinking too fast', 3] : k.stall ? [fam === 'a' ? 'astall' : '', '', 1.6]
          : air && Math.abs(k.bank) > 37 && k.agl > 130 ? ['bank', 'Too much bank', 3.4] : k.agl < 500 && !k.gear && k.kt < k.vapp * 1.35 && k.vs < -100 && !w.climbing ? ['lowgear', 'Wheels are up. Tap Gear', 4] : air && k.agl < 245 && k.agl > 60 && k.gear && !k.flapsOk && k.kt < k.vapp * 1.25 && k.vs < -100 && !w.climbing ? ['lowflaps', 'Flaps are not set for landing', 4] : air && w.climbing && k.agl < 700 && k.vs < -250 && once('ds') ? ['dontsink', 'Do not sink: keep climbing', 4] : k.low ? ['glide', 'You are below the glide path', 4] : null;
        if (W && W[0] && t - (w.warnT ?? -9) > W[2]) { w.warnT = t; say(W[0], W[1]); } }
      if (up && k.vs > 300 && w.rolled) w.climbing = true; if (k.agl > 1500 || (w.climbing && k.agl < 60 && k.vs < -200)) { w.climbing = false; w.rolled = false; }
    }
    w.agl = k.agl; w.kt = k.kt;
  }
  return { update, reset, human, say, log };
}
