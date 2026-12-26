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
      components: { Footer: './src/components/Footer.astro' },
      // Copy gives the block as shown, comment lines included.
      expressiveCode: { frames: { removeCommentsWhenCopyingTerminalFrames: false } },
      editLink: { baseUrl: 'https://github.com/harshaanNihal/lazynotch/edit/planner/docs-site/' },
      social: [
        { icon: 'laptop', label: 'lazyNotch home', href: '/lazynotch/' },
        { icon: 'github', label: 'Source on GitHub', href: 'https://github.com/harshaanNihal/lazynotch' },
      ],
      sidebar: [
        { label: 'Get started', items: [page('Overview', 'index'), page('Install and first run', 'install')] },
        {
          label: 'Using lazyNotch',
          items: [
            page('The notch', 'notch'),
            page('Fleet and agents', 'fleet'),
            page('Keyboard and mouse', 'keyboard'),
            page('Settings reference', 'settings'),
            page('What lazyNotch reads and sends', 'privacy'),
            page('Troubleshooting', 'troubleshooting'),
          ],
        },
        {
          label: 'Extensions',
          items: [
            page('Extensions overview', 'extensions'),
            page('Day', 'extensions/day'),
            page('Music', 'extensions/music'),
            page('Screens', 'extensions/screens'),
            page('Rewrite', 'extensions/rewrite'),
            page('Dispatch', 'extensions/dispatch'),
            page('Spend', 'extensions/spend'),
            page('Local services', 'extensions/local-services'),
            page('Agent tools', 'extensions/agent-tools'),
            page('Edge glow', 'extensions/edge-glow'),
            page('Mascots', 'extensions/mascots'),
          ],
        },
        { label: 'Themes', items: [page('Themes', 'themes')] },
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
      ],
    }),
  ],
});
