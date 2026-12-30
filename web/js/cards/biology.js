import { slideCard } from '../slides.js';
import { pictures, talks } from '../slides/biology.js';

export default slideCard({
  id: 'biology', name: 'Biology',
  talks, pictures,
});
