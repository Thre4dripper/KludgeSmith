// One place for the facts the landing page, the docs and the structured data all repeat.

export const SITE = {
  name: 'KludgeSmith',
  url: 'https://kludgesmith.ijlalahmad.dev',
  title: 'KludgeSmith: Royal Kludge keyboard software for Mac (RK S98)',
  description:
    'Free, open-source macOS app for Royal Kludge keyboards. Control RGB lighting, per-key colours, key mapping, the RK S98 screen and Music Sync on your Mac. No driver needed.',
  socialTitle: 'KludgeSmith: Royal Kludge keyboard software for Mac',
  socialDescription:
    'Lighting, per-key RGB, key mapping, screen animations and Music Sync for Royal Kludge keyboards, natively on macOS. Free and open source.',
  ogImage: '/og-image.jpg',
  ogImageAlt: 'The KludgeSmith app controlling an RK S98 keyboard on macOS',
  repo: 'https://github.com/Thre4dripper/KludgeSmith-MacApp',
  releases: 'https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest',
  author: { name: 'Thre4dripper', url: 'https://github.com/Thre4dripper' },
} as const;

export const LINKS = {
  download: SITE.releases,
  source: SITE.repo,
  allReleases: `${SITE.repo}/releases`,
  contributing: `${SITE.repo}/blob/main/CONTRIBUTING.md`,
  security: `${SITE.repo}/blob/main/SECURITY.md`,
  keyboardIssue: `${SITE.repo}/issues/new?template=keyboard_support.yml`,
  issues: `${SITE.repo}/issues`,
} as const;

/** Questions on the landing page and in its FAQPage structured data. /docs/faq/ (faq.md) repeats them with a few more. */
export const FAQ: { q: string; a: string }[] = [
  {
    q: 'Is there Royal Kludge software for Mac?',
    a: "RK's own configuration software is Windows-only. KludgeSmith is a free, open-source, unofficial macOS app that controls Royal Kludge keyboards such as the RK S98 directly over USB.",
  },
  {
    q: 'Do I need to install a driver?',
    a: "No. KludgeSmith uses macOS's built-in USB HID support. No driver, no admin rights, no Wine or CrossOver.",
  },
  {
    q: 'Does it work over Bluetooth or the 2.4 GHz dongle?',
    a: 'Settings need the USB cable: over Bluetooth or the 2.4 GHz dongle the keyboard only sends keystrokes. Everything you set over USB, including lighting, the key map and the screen image, stays on the keyboard when you go wireless. The app tells you when your keyboard is connected wirelessly.',
  },
  {
    q: 'Why does it ask for Input Monitoring?',
    a: "The keyboard's settings channel sits on the same USB interface as its keys, and macOS protects that whole interface. KludgeSmith only uses the settings channel and never reads what you type.",
  },
  {
    q: 'Can it damage my keyboard?',
    a: 'KludgeSmith never touches firmware and never uses the legacy commands known to brick some boards. It checks the keyboard\'s identity before every write and avoids anything that would wear out its memory. If something looks off, a factory reset brings the defaults back.',
  },
  {
    q: 'Is KludgeSmith made by Royal Kludge?',
    a: "No. It's an independent community project and isn't affiliated with or endorsed by Royal Kludge. Product names are used only to describe compatibility.",
  },
];
