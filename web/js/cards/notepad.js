import { icon, store } from '../ui.js';

/** Removes one note and keeps at least an empty one. */
export function removeNote(notes, index) {
  const left = notes.filter((_, i) => i !== index);
  return { notes: left.length ? left : [{ text: '', bold: false }], index: Math.max(0, Math.min(index, left.length - 1)) };
}

export default {
  id: 'notepad', name: 'Notepad',
  html: `<div class="body"><textarea aria-label="Note" placeholder="Write a note…" autocapitalize="sentences"></textarea><div class="tools"><button type="button" aria-label="Previous note">${icon.back}</button><span class="n"></span><button type="button" aria-label="Next note">${icon.forward}</button><button type="button" aria-label="New note">${icon.plus}</button><button type="button" aria-label="Bold note" class="b">B</button><button type="button" aria-label="Delete note">${icon.trash}</button><button type="button" class="done" hidden>Done</button></div></div>`,
  run(card, app) {
    const $ = q => card.querySelector(q);
    const field = $('textarea');
    const [previous, next, add, bold, bin, done] = card.querySelectorAll('.tools button');
    let notes = store.get('notes', [{ text: '', bold: false }]);
    if (!Array.isArray(notes) || !notes.length) notes = [{ text: '', bold: false }];
    let index = Math.min(store.get('notes.index', 0), notes.length - 1);
    let warned = false;

    const save = () => {
      const kept = store.set('notes', notes);
      store.set('notes.index', index);
      if (!kept && !warned) app.toast('This note can’t be saved here. Copy it somewhere safe.');
      warned = !kept;
    };
    const draw = () => {
      const note = notes[index];
      if (field.value !== note.text) field.value = note.text;
      field.classList.toggle('strong', note.bold);
      $('.n').textContent = `${index + 1}/${notes.length}`;
      previous.disabled = next.disabled = notes.length < 2;
      bold.setAttribute('aria-pressed', note.bold);
      bin.disabled = notes.length === 1 && !note.text;
    };
    const turn = by => { index = (index + by + notes.length) % notes.length; save(); draw(); field.scrollTop = 0; };
    field.oninput = () => { notes[index].text = field.value; save(); draw(); };
    field.onfocus = () => { done.hidden = false; };
    field.onblur = () => { done.hidden = true; };
    // Pressing Done must not take the focus first, or the button would vanish before the tap lands.
    done.addEventListener('pointerdown', event => event.preventDefault());
    done.onclick = () => field.blur();
    previous.onclick = () => turn(-1);
    next.onclick = () => turn(1);
    add.onclick = () => { notes.push({ text: '', bold: false }); index = notes.length - 1; save(); draw(); field.focus(); };
    bold.onclick = () => { notes[index].bold = !notes[index].bold; save(); draw(); };
    bin.onclick = () => {
      const gone = notes[index], place = index;
      ({ notes, index } = removeNote(notes, index));
      save();
      draw();
      if (!gone.text) return;
      app.toast('Note deleted', 'Undo', () => {
        if (notes.length === 1 && !notes[0].text) notes = [gone]; else notes.splice(Math.min(place, notes.length), 0, gone);
        index = Math.min(place, notes.length - 1);
        save();
        draw();
      });
    };
    draw();
    return {};
  },
};
