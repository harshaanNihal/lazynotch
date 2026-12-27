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
        MarkdownContent: './src/components/MarkdownContent.astro',
        PageFrame: './src/components/PageFrame.astro',
        PageTitle: './src/components/PageTitle.astro',
        TwoColumnContent: './src/components/TwoColumnContent.astro',
      },
      customCss: ['./src/styles/look.css'],
      // Copy gives the block as shown, comment lines included.
      expressiveCode: {
        // Not Starlight's own pair: its dark one draws strings in amber, which here only means "needs you".
        themes: ['github-dark', 'github-light'],
        useStarlightUiThemeColors: true,
        defaultProps: { wrap: true, overridesByLang: { sh: { frame: 'none' } } },
        frames: { removeCommentsWhenCopyingTerminalFrames: false },
        styleOverrides: { borderRadius: '12px', borderColor: 'transparent', codeFontSize: '14px', frames: { frameBoxShadowCssValue: 'none' } },
      },
      editLink: { baseUrl: 'https://github.com/harshaanNihal/lazynotch/edit/planner/docs-site/' },
      social: [
        { icon: 'laptop', label: 'lazyNotch home', href: '/lazynotch/' },
        { icon: 'github', label: 'Source on GitHub', href: 'https://github.com/harshaanNihal/lazynotch' },
      ],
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
      ],
    }),
  ],
});
