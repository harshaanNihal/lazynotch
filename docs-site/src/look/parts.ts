/** The one table that says which part of the drawing a page belongs to. */
const PART_OF: Record<string, number> = {
  notch: 1,
  keyboard: 1,
  'guides/no-notch-or-several-screens': 1,
  'concepts/agents-and-sessions': 2,
  fleet: 3,
  'guides/tmux-and-herdr': 3,
  'guides/several-claude-accounts': 3,
  'first-session': 4,
  'concepts/hooks': 5,
  'concepts/how-it-works': 5,
  'files-and-events': 5,
  'guides/claude-code': 6,
  'guides/codex': 6,
  'guides/devin': 6,
  'guides/cursor': 6,
  extensions: 7,
  'concepts/core-and-extensions': 7,
  'develop/extension': 7,
  privacy: 8,
};

export const partOf = (slug: string): number | undefined => PART_OF[slug] ?? (slug.startsWith('extensions/') ? 7 : undefined);

// Wording from the docs pages; keep the two in step.
export const PARTS: { title: string; text: string[]; head: string; note: string; more?: string[] }[] = [
  {
    title: 'The notch',
    text: [
      'The closed notch is a dark band around the hardware notch, with an ear on each side. The ears tell you what your agents are doing without opening anything.',
      'Click the notch to open the panel. Click again to close it. On a display with no hardware notch, lazyNotch draws its own.',
    ],
    head: 'There is no Dock icon',
    note: 'Open lazyNotch again from Spotlight or Finder, or turn on <b>Show in the menu bar</b> in <b>Settings › General</b>.',
  },
  {
    title: 'Creatures',
    text: [
      'A creature stands for one agent session. Its colour is its mood.',
      'Amber and glowing: needs you. Lively: busy. Dim: resting. Dark: asleep, after 5 quiet minutes.',
    ],
    head: 'Only one state waits for you',
    note: '<b>Needs you</b> is the only state that waits for your answer.',
    more: ['first-session', 'extensions/mascots'],
  },
  {
    title: 'Fleet',
    text: [
      'Fleet lists every agent session lazyNotch knows about and lets you answer them.',
      'Click a creature or a row to see that session.',
    ],
    head: 'Sessions tidy themselves',
    note: 'A sleeping session leaves Fleet after 5 hours by default. It returns when it sends its next event.',
  },
  {
    title: 'Permission card',
    text: [
      'When Claude Code asks before a tool call, the card shows the command and two choices, <b>Yes</b> and <b>No</b>.',
      'Click <b>Yes</b>, or press Cmd+Return. If you choose <b>No</b>, the agent is told that you refused. The notch can answer for 285 seconds. After that, answer in the terminal.',
    ],
    head: 'Codex and Devin',
    note: 'Only Claude Code requests can be answered in the notch.',
    more: ['fleet#answering', 'guides/claude-code'],
  },
  {
    title: 'The hook',
    text: [
      'A hook is a command that an agent runs on an event. Its script sends one JSON message to a local socket on your Mac.',
      'With lazyNotch closed, the script exits without output, and your agent carries on.',
    ],
    head: 'You can see the edit first',
    note: 'In Setup, <b>Customize</b> and then <b>Show changes</b> shows the edit before anything is added.',
  },
  {
    title: 'Your agents',
    text: [
      'lazyNotch watches Claude Code, Codex and Devin, and Cursor if you switch it on, through hooks it adds to their config, and it lists other agent processes it finds running.',
      'A hookless agent, such as <code>gemini</code> or <code>aider</code>, has no permission cards, and you cannot answer it from the notch.',
    ],
    head: 'Codex needs one more step',
    note: 'In the Codex command-line tool, run <code>/hooks</code> and approve the lazyNotch hook.',
  },
  {
    title: 'Extensions',
    text: [
      'Extensions add features to Fleet: Day, Music, Screens, Spend and eight more. Each is off until you switch it on.',
      'An extension that is off costs nothing. It starts no timers, watchers or helper processes and makes no requests.',
    ],
    head: 'Two presets',
    note: '<b>Minimal</b> and <b>Everything</b>, in <b>Settings › Extensions</b>.',
  },
  {
    title: 'What leaves your Mac',
    text: [
      'Agent hook events go to a local socket only. A new install, with no setting changed, only asks your <code>gh</code> CLI about the branch of any session in a Git repository.',
      'Everything else on the network is opt-in or comes from an extension you switch on.',
    ],
    head: 'Look it up in the app',
    note: '<b>Settings › What lazyNotch touches</b> lists every host.',
    more: ['faq', 'update-uninstall'],
  },
];

/** The part's own pages from the table, then its related ones. */
export const partLinks = (n: number) => [
  ...Object.keys(PART_OF).filter((slug) => PART_OF[slug] === n),
  ...(PARTS[n - 1].more ?? []),
];
