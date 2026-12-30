import { slideCard } from '../slides.js';
import { pictures, talks } from '../slides/physics.js';

export default slideCard({
  id: 'physics', name: 'Physics',
  talks, pictures,
});
