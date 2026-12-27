import { unified } from '@astrojs/markdown-remark';
import starlight from '@astrojs/starlight';
import { defineConfig } from 'astro/config';
import ids from './ids.mjs';

const page = (label, slug) => ({ label, slug });

export default defineConfig({
  site: 'https://harshaannihal.github.io',
  base: '/lazynotch/docs',
  trailingSlash: 'never',
  build: { format: 'file' },
  // Smartypants off: the pages' quotes and apostrophes are published as written.
  markdown: { processor: unified({ rehypePlugins: [ids], smartypants: false }) },
  integrations: [
    starlight({
      title: 'lazyNotch docs',
      components: {
        Footer: './src/components/Footer.astro',
        Header: './src/components/Header.astro',
        MarkdownContent: './src/components/MarkdownContent.astro',
        PageSidebar: './src/components/PageSidebar.astro',
        PageTitle: './src/components/PageTitle.astro',
      },
      customCss: ['../site/base.css', '../site/notch.css', './src/styles/docs.css'],
      markdown: { headingLinks: false },
      // Copy gives the block as shown, comment lines included.
      expressiveCode: {
        themes: ['github-dark'],
        useStarlightUiThemeColors: false,
        defaultProps: { wrap: false },
        frames: { removeCommentsWhenCopyingTerminalFrames: false },
        styleOverrides: { borderRadius: '12px', borderColor: '#222b4d', codeBackground: '#0b1128', codeFontSize: '14px', frames: { frameBoxShadowCssValue: 'none', terminalBackground: '#0b1128', editorBackground: '#0b1128' } },
      },
      // Two sections start open, and the one with the current page.
      sidebar: [
        {
          label: 'Get started',
          items: [
            page('Overview', 'index'),
            page('5-minute start', 'start'),
            page('Install and first run', 'install'),
            page('Your first session', 'first-session'),
            page('Update and uninstall', 'update-uninstall'),
          ],
        },
        {
          label: 'Concepts',
          items: [
            page('How it works', 'concepts/how-it-works'),
            page('Agents and sessions', 'concepts/agents-and-sessions'),
            page('Hooks', 'concepts/hooks'),
            page('Core and extensions', 'concepts/core-and-extensions'),
          ],
        },
        {
          label: 'Using lazyNotch',
          items: [
            page('The notch', 'notch'),
            page('Fleet and agents', 'fleet'),
            page('Keyboard and mouse', 'keyboard'),
            page('Settings reference', 'settings'),
            page('Themes', 'themes'),
            page('What lazyNotch reads and sends', 'privacy'),
          ],
        },
        {
          label: 'Guides',
          items: [
            page('Claude Code', 'guides/claude-code'),
            page('Codex', 'guides/codex'),
            page('Devin', 'guides/devin'),
            page('Cursor', 'guides/cursor'),
            page('Several Claude accounts', 'guides/several-claude-accounts'),
            page('tmux and Herdr', 'guides/tmux-and-herdr'),
            page('No notch, or several screens', 'guides/no-notch-or-several-screens'),
            page('Make it quiet', 'guides/quiet-setup'),
            page('Your own scripts', 'guides/own-scripts'),
          ],
        },
        {
          label: 'Extensions',
          items: [
            page('Extensions overview', 'extensions'),
            page('Day', 'extensions/day'),
            page('Music', 'extensions/music'),
            page('Screens', 'extensions/screens'),
            page('Shelf', 'extensions/shelf'),
            page('Rewrite', 'extensions/rewrite'),
            page('Dispatch', 'extensions/dispatch'),
            page('Spend', 'extensions/spend'),
            page('Local services', 'extensions/local-services'),
            page('Agent tools', 'extensions/agent-tools'),
            page('Edge glow', 'extensions/edge-glow'),
            page('Mascots', 'extensions/mascots'),
            page('Voice typing', 'extensions/voice'),
          ],
        },
        {
          label: 'Build on lazyNotch',
          items: [
            page('How lazyNotch is put together', 'develop'),
            page('Build an extension', 'develop/extension'),
            page('Build a theme', 'develop/theme'),
            page('Contribute', 'develop/contribute'),
            { label: 'Source on GitHub', link: 'https://github.com/harshaanNihal/lazynotch' },
          ],
        },
        {
          label: 'Help and reference',
          items: [
            page('Troubleshooting', 'troubleshooting'),
            page('Questions and answers', 'faq'),
            page('Glossary', 'glossary'),
            page('Files and events', 'files-and-events'),
            page('What\'s new', 'whats-new'),
          ],
        },
      ].map((group) => ({ ...group, collapsed: !['Get started', 'Using lazyNotch'].includes(group.label) })),
    }),
  ],
});
