import { slideCard } from '../slides.js';
import { pictures, talks } from '../slides/chemistry.js';

export default slideCard({
  id: 'chemistry', name: 'Chemistry',
  talks, pictures,
});
