# Builds the app for each database and copies both into a small image, which starts the one
# that DATABASE_URL names. Settings come from the environment; see README.md.
# Keep these versions in step with mise.toml.
ARG ELIXIR_VERSION=1.20.5
ARG OTP_VERSION=29.2.1
ARG DEBIAN_VERSION=trixie-20261218-slim

ARG BUILDER_IMAGE="docker.io/hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="docker.io/debian:${DEBIAN_VERSION}"

FROM ${BUILDER_IMAGE} AS builder

# install build dependencies
RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential git \
  && rm -rf /var/lib/apt/lists/*

# prepare build dir
WORKDIR /app

# install hex + rebar
RUN mix local.hex --force \
  && mix local.rebar --force

# set build ENV
ENV MIX_ENV="prod"
ENV ELIXIR_ERL_OPTIONS="+fnu"

# install mix dependencies
COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

# copy compile-time config files before we compile dependencies
# to ensure any relevant config change will trigger the dependencies
# to be re-compiled.
COPY config/config.exs config/${MIX_ENV}.exs config/
# Each database has its own build, and the dependencies are the same in both.
RUN mix deps.compile \
  && mkdir _build/sqlite \
  && cp -r _build/prod _build/sqlite/

RUN mix assets.setup

COPY priv priv

COPY lib lib

# Compile the release
RUN mix compile

COPY assets assets

# compile assets
RUN mix assets.deploy

# Changes to config/runtime.exs don't require recompiling the code
COPY config/runtime.exs config/

COPY rel rel
RUN DATABASE=postgres mix release --path /release/postgres \
  && DATABASE=sqlite mix release --path /release/sqlite

# start a new build stage so that the final image will only contain
# the compiled release and other runtime necessities
FROM ${RUNNER_IMAGE} AS final

RUN apt-get update \
  && apt-get install -y --no-install-recommends libstdc++6 openssl libncurses6 locales ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Set the locale
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
  && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR /app

# The app writes only to /tmp, and to /data with SQLite, so the rest of the filesystem can be
# read-only.
# Distribution is off: there is one copy of the app and nothing connects to its shell.
ENV MIX_ENV="prod" \
  PORT="8080" \
  RELEASE_TMP="/tmp" \
  RELEASE_DISTRIBUTION="none" \
  ERL_CRASH_DUMP="/tmp/erl_crash.dump"

COPY --from=builder /release ./
COPY rel/docker/start ./

# Numeric, so Kubernetes can check that it isn't root.
RUN mkdir /data && chown 65532:65532 /data
USER 65532:65532
EXPOSE 8080

CMD ["/app/start"]
