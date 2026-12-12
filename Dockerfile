FROM hexpm/elixir:1.20.5-erlang-29.1.3-alpine-3.24.4 AS builder
RUN apk add --no-cache build-base sqlite-dev
ENV MIX_ENV=prod EXQLITE_USE_SYSTEM=1
WORKDIR /build
RUN mix local.hex --force && mix local.rebar --force
COPY mix.exs mix.lock ./
COPY config/config.exs config/prod.exs config/
RUN mix deps.get --only prod --check-locked && mix deps.compile
COPY lib lib
COPY priv priv
COPY config/runtime.exs config/
# The non-root release must also work from a checkout created with umask 077.
RUN chmod -R a+rX priv config/runtime.exs \
    && mix compile --warnings-as-errors && mix release

FROM alpine:3.24.4
RUN apk add --no-cache libstdc++ libcrypto3 ncurses-libs sqlite sqlite-libs so:libsctp.so.1 ca-certificates \
    && addgroup -S app && adduser -S -G app -h /app app \
    && mkdir /data && chown app:app /data && chmod 700 /data
WORKDIR /app
COPY --from=builder /build/_build/prod/rel/workspace ./
COPY --chmod=755 docker/start docker/admin bin/
ENV RELEASE_DISTRIBUTION=none ERL_CRASH_DUMP=/dev/null \
    ERL_FLAGS="+S 2:2 +sbwt none +sbwtdcpu none +sbwtdio none"
USER app
EXPOSE 4000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:4000/health || exit 1
CMD ["bin/start"]
