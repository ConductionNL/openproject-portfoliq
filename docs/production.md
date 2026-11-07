# The twin in production

How to build and run the OpenProject twin: OpenProject 17.9.1 with openproject-thematiq (the look) and
openproject-planniq (the logic), and how to fill it with one of the twin's example organisations (change
`demo-data`, ADR 0020).

## Build

From the planniq checkout, with the thematiq checkout next to it (`OPschermen/openproject-thematiq`):

```bash
docker build -f docker/Dockerfile --build-context thematiq=../openproject-thematiq --target production -t openproject-twin:17.9.1 .
```

The image is OpenProject's official all-in-one image with both plugins installed. Use OpenProject's own
documentation for volumes, the database, mail and HTTPS; nothing about that changes.

## Settings an instance of the twin needs

- **An Enterprise token** (ADR 0038): enter OpenProject's own token under Administration, Enterprise edition.
  Portfolios, programs and resource management need it. Never commit a token.
- **Gravatar off** (Administration, Avatars): with Gravatar on, everyone without a photo goes to gravatar.com and the
  twin's portraits never show (thematiq `docs/components.md`). It also keeps e-mail hashes away from a third party.
- **External apps** (Administration, Thematiq design, External apps), or `THEMATIQ_EXTERNAL_APPS`: the addresses of
  Nextcloud, Open-Xchange, Element, XWiki, Forgejo and BigBlueButton.
- **The project attributes of planniq**: the migration creates them; `rake planniq:seed` repairs them.

## Fill it with an example organisation

On an empty instance (only OpenProject's own demo projects):

```bash
docker exec <container> bash -lc 'cd /app && bundle exec rake "planniq:demo[schleswig_holstein]"'
```

or `planniq:demo[european_commission]`. The seed makes the portfolios, programs, trains, teams and projects of the
twin's Projects screens, with the twin's IDs where they are free, their levels, ways of working, leads with their
roles, members, statuses, progress and finish dates, and for Schleswig-Holstein the wiki pages: Ways of working, the
object guide and minutes. The people get addresses at example.org and a random password; an administrator sets a
password for whoever needs to sign in.

It refuses an instance that already holds other projects; `FORCE=1` adds the organisation anyway. It never changes a
project it did not make: a project whose identifier exists is kept as it is. A run is all or nothing.

## What the example data does not hold yet

- Work items beyond one per project that carries its progress: the work items of the screens come with the changes
  that build their pages (goals, epics, risks, decisions).
- The wiki pages of Team Identity, Website relaunch Kiel and Citizen portal Flensburg: those projects are not on the
  twin's Projects screen, so the seed skips them and says so.

## Keep the demo current

Its dates run from the week it was seeded. Once a week, or before showing it:

```bash
docker exec <container> bash -lc 'cd /app && bundle exec rake planniq:demo_refresh'
```

It moves every planning date forward to this week, in whole weeks. A demo seeded before 7 November 2026 has no week of its own yet: run it once with `WEEKS=n`.
