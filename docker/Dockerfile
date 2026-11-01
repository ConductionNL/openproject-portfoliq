# OpenProject with this plugin installed: a development image, and with --target production the twin's image.
# Build from the repository root: docker build -f docker/Dockerfile -t openproject-planniq:dev .
# See https://www.openproject.org/docs/installation-and-operations/installation/docker/ ("Using this container with custom plugins").
#
# Two targets. Without --target you get OpenProject with planniq alone. With --target both, openproject-thematiq is
# installed next to it, as the designs are meant to be seen. That target needs the thematiq checkout as the named
# build context "thematiq": docker build --build-context thematiq=../openproject-thematiq --target both ...

# Pinned to the release the plugin is tested on, the same one openproject-thematiq pins. The :17 tag moves with
# every 17.x release.
FROM openproject/openproject:17.9.1@sha256:1931b0bcdceb07c38293c3afafa7fe3da09e9fa76144604b92813d6c6d05c695 AS base

# Planniq with thematiq, as the twin's screens show it.
FROM base AS both

COPY --from=thematiq . /app/custom-plugins/openproject-thematiq
COPY . /app/custom-plugins/openproject-planniq
COPY docker/Gemfile.plugins.both /app/Gemfile.plugins

RUN bundle config unset deployment && bundle install && bundle config set deployment 'true'

# The production image of the twin (change demo-data): the same as "both", with labels. Nothing is seeded at build
# time; docs/production.md says how to start it and fill it with an example organisation.
FROM both AS production

LABEL org.opencontainers.image.title="OpenProject twin"       org.opencontainers.image.description="OpenProject 17.9.1 with openproject-thematiq (look) and openproject-planniq (logic)"       org.opencontainers.image.source="https://github.com/Giplat/planniq"

# Planniq alone. It stays the last stage, so a build without --target gives this image.
FROM base AS planniq

COPY . /app/custom-plugins/openproject-planniq
COPY docker/Gemfile.plugins /app/Gemfile.plugins

RUN bundle config unset deployment && bundle install && bundle config set deployment 'true'
