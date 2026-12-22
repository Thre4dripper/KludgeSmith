// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

const SITE = 'https://kludgesmith.ijlalahmad.dev';
const REPO = 'https://github.com/Thre4dripper/KludgeSmith-MacApp';

export default defineConfig({
  site: SITE,
  // The changelog page imports ../CHANGELOG.md from the repository root.
  vite: { server: { fs: { allow: ['..'] } } },
  integrations: [
    starlight({
      title: 'KludgeSmith',
      description: 'Documentation for KludgeSmith, the free macOS app for Royal Kludge keyboards such as the RK S98.',
      logo: { src: './src/assets/logo.png', alt: 'KludgeSmith' },
      favicon: '/favicon-32.png',
      social: [{ icon: 'github', label: 'GitHub', href: REPO }],
      editLink: { baseUrl: `${REPO}/edit/main/site/` },
      customCss: ['./src/styles/docs.css'],
      // The home page's design has its own 404 (src/pages/404.astro).
      disable404Route: true,
      head: [
        { tag: 'meta', attrs: { property: 'og:image', content: `${SITE}/og-image.jpg` } },
        { tag: 'meta', attrs: { property: 'og:image:width', content: '1200' } },
        { tag: 'meta', attrs: { property: 'og:image:height', content: '630' } },
        { tag: 'meta', attrs: { name: 'twitter:image', content: `${SITE}/og-image.jpg` } },
        { tag: 'link', attrs: { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' } },
        { tag: 'link', attrs: { rel: 'manifest', href: '/site.webmanifest' } },
      ],
      sidebar: [
        { label: 'Start here', items: ['docs', 'docs/install', 'docs/permissions'] },
        {
          label: 'Guides',
          items: ['docs/lighting', 'docs/per-key-rgb', 'docs/key-mapping', 'docs/screen', 'docs/music-sync', 'docs/clock-and-menu-bar'],
        },
        { label: 'Keyboards', items: ['docs/keyboards', 'docs/wireless', 'docs/safety'] },
        { label: 'Help', items: ['docs/faq', 'docs/troubleshooting'] },
        {
          label: 'Project',
          items: [
            'docs/privacy',
            { label: 'Changelog', link: '/docs/changelog/' },
            { label: 'Contributing', link: `${REPO}/blob/main/CONTRIBUTING.md` },
            { label: 'Releases', link: `${REPO}/releases` },
          ],
        },
      ],
    }),
  ],
});
