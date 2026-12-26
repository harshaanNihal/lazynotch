/** Switches the working Mac to a scene; the band's creature follows it. */
export function show(mac: HTMLElement, scene: string) {
  mac.dataset.s = scene;
  const pet = document.querySelector<HTMLElement>('.drop .pet');
  if (pet) pet.dataset.mood = ({ needs: 'needs', done: 'idle', term: 'asleep' } as Record<string, string>)[scene] ?? 'working';
}
