import type { StarlightRouteData } from '@astrojs/starlight/route-data';

type Entry = StarlightRouteData['sidebar'][number];
export type Link = Extract<Entry, { type: 'link' }>;

const base = import.meta.env.BASE_URL.replace(/\/$/, '');
export const slugOf = (href: string) => href.replace(base + '/', '').replace(/\.html$/, '');

/** The page's own entry in the sidebar, the only page list there is. */
export const pages = (sidebar: Entry[]): Link[] => sidebar.flatMap((e) => (e.type === 'link' ? [e] : pages(e.entries)));
export const currentSlug = (sidebar: Entry[]) => slugOf(pages(sidebar).find((l) => l.isCurrent)?.href ?? '');
