FROM alpine:3.25.0 AS base

ARG FREESWITCH_VERSION="v1.11.5"
ARG SOFIA_VERSION="v1.13.20"
ARG SPANDSP_VERSION="v3.1.2"
ARG LIBKS_VERSION="v2.1.0"
ARG SIGNALWIRE_C_VERSION="v2.0.7"

FROM base AS deps

ARG FREESWITCH_VERSION
ARG SOFIA_VERSION
ARG SPANDSP_VERSION
ARG LIBKS_VERSION
ARG SIGNALWIRE_C_VERSION

RUN \
  apk --no-cache upgrade \
  && apk --no-cache add \
    git

RUN \
  git clone --depth 1 --branch "${FREESWITCH_VERSION}" https://github.com/signalwire/freeswitch /freeswitch \
  && rm -rf /freeswitch/.git \
  && git clone --depth 1 --branch "${SOFIA_VERSION}" https://github.com/freeswitch/sofia-sip /libdeps/sofia-sip \
  && rm -rf /libdeps/sofia-sip/.git \
  && git clone --depth 1 --branch "${SPANDSP_VERSION}" https://github.com/freeswitch/spandsp /libdeps/spandsp \
  && rm -rf /libdeps/spandsp/.git \
  && git clone --depth 1 --branch "${LIBKS_VERSION}" https://github.com/signalwire/libks /libdeps/libks \
  && rm -rf /libdeps/libks/.git \
  && git clone --depth 1 --branch "${SIGNALWIRE_C_VERSION}" https://github.com/signalwire/signalwire-c /libdeps/signalwire-c \
  && rm -rf /libdeps/signalwire-c/.git


FROM base AS builder-sofia

COPY --from=deps /libdeps/sofia-sip ./libdeps/sofia-sip
COPY patches/sofia-sip/. ./patches

RUN \
  apk --no-cache upgrade \
  && apk add --no-cache \
    build-base \
    autoconf \
    automake \
    libtool \
    openssl-dev \
    glib-dev \
    lksctp-tools-dev

RUN \
  cd ./libdeps/sofia-sip \
  && for i in /patches/*.patch; do [ -e "$i" ] || break; patch -p1 -i "$i"; done \
  && ./bootstrap.sh \
  && ./configure --prefix=/usr --enable-sctp --with-openssl --without-doxygen --enable-static=no \
  && make -j$(nproc --all) \
  && make DESTDIR=/build install


FROM base AS builder-spandsp

COPY --from=deps /libdeps/spandsp ./libdeps/spandsp

RUN \
  apk --no-cache upgrade \
  && apk add --no-cache \
    build-base \
    autoconf \
    automake \
    libtool \
    tiff-dev \
    libjpeg-turbo-dev \
    util-linux-misc \
    xz-dev

RUN \
  cd ./libdeps/spandsp \
  && ./bootstrap.sh \
  && ./configure --prefix=/usr --enable-static=no \
  && make -j$(nproc --all) \
  && make DESTDIR=/build install


FROM base AS builder-libks

COPY --from=deps /libdeps/libks ./libdeps/libks

RUN \
  apk --no-cache upgrade \
  && apk add --no-cache \
    build-base \
    cmake \
    openssl-dev \
    util-linux-dev

RUN \
  cd ./libdeps/libks \
  && cmake -S . -B build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DWITH_PACKAGING=OFF \
  && cmake --build build -j$(nproc --all) \
  && DESTDIR=/build cmake --install build


FROM base AS builder-signalwire

# signalwire-c locates libks2 through pkg-config, so it has to be installed here
COPY --from=deps /libdeps/signalwire-c ./libdeps/signalwire-c
COPY --from=builder-libks /build/. .

RUN \
  apk --no-cache upgrade \
  && apk add --no-cache \
    build-base \
    cmake \
    openssl-dev \
    util-linux-dev

RUN \
  cd ./libdeps/signalwire-c \
  && cmake -S . -B build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
  && cmake --build build -j$(nproc --all) \
  && cp copyright build/copyright \
  && DESTDIR=/build cmake --install build


FROM base AS builder-freeswitch

COPY --from=deps /freeswitch/ ./app
#COPY modules.conf ./app
COPY --from=builder-sofia /build/. .
COPY --from=builder-spandsp /build/. .
COPY --from=builder-libks /build/. .
COPY --from=builder-signalwire /build/. .
COPY patches/freeswitch/. ./patches

RUN \
  apk --no-cache upgrade \
  && apk add --no-cache \
    build-base \
    autoconf \
    automake \
    libtool \
    libjpeg-turbo-dev \
    zlib-dev \
    sqlite-dev \
    curl-dev \
    libnatpmp-dev \
    pcre2-dev \
    speex-dev \
    speexdsp-dev \
    miniupnpc-dev \
  # mod_enum
    ldns-dev \
    libedit-dev \
    diffutils \
    nasm \
    python3-dev \
    py3-setuptools \
    linux-headers \
    util-linux-dev \
    unixodbc-dev \
    libpq-dev \
    mariadb-dev \
    mpg123-dev \
    tiff-dev \
    flite-dev \
    lua5.3-dev \
    perl-dev \
    opus-dev \
    portaudio-dev \
  # mod_sangoma_codec
    sngtc_client-dev \
  # mod_shout
    libshout-dev\
    lame-dev \
  # mod_snmp
    net-snmp-dev\
  # mod_sndfile
    libsndfile-dev \
  # mod_verto / mod_signalwire: libks2 and signalwire-client-c2 are built from source
    openssl-dev \
  # mod_av
    ffmpeg-dev \
    x264-dev \
  # SRTP: FreeSWITCH no longer ships its own copy of libsrtp
    libsrtp-dev

RUN \
  cd /app \
  && for i in /patches/*.patch; do [ -e "$i" ] || break; patch -p1 -i "$i"; done \
  && ./bootstrap.sh -j \
  && ./configure \
    --prefix=/usr \
    --sysconfdir=/etc \
    --localstatedir=/var \
    # follow Redhat/SUSE package layout
    --enable-fhs \
    --with-scriptdir=/etc/freeswitch/scripts \
    --with-rundir=/run/freeswitch \
    --with-logfiledir=/var/log/freeswitch \
    --with-dbdir=/var/spool/freeswitch/db \
    --with-certsdir=/etc/freeswitch/certs \
    --with-python3 \
    --enable-core-odbc-support \
    --enable-core-pgsql-support \
    --enable-zrtp \
    --enable-system-lua \
  && make -j$(nproc) \
  && make install \
  && make DESTDIR=/build install \
  && test -f /build/usr/lib/freeswitch/mod/mod_av.so \
  && test -f /build/usr/lib/freeswitch/mod/mod_signalwire.so \
  && make DESTDIR=/build samples-conf \
  && make DESTDIR=/build cd-moh-install \
  && make DESTDIR=/build cd-sounds-install \
  && ldd $(which freeswitch) | cut -d" " -f3 | xargs tar --dereference -cf /build/libs.tar


FROM base AS runner

ARG WORKER_USER_ID=499

COPY --from=builder-freeswitch /build/. .
COPY --from=builder-spandsp /build/usr/lib/libspandsp.so* /usr/lib/
COPY --from=builder-sofia /build/usr/lib/libsofia-sip-ua*.so* /usr/lib/
COPY --from=builder-libks /build/usr/lib/libks2.so* /usr/lib/
COPY --from=builder-signalwire /build/usr/lib/libsignalwire_client2.so* /usr/lib/

# Keep a pristine copy of the default configuration. A volume mounted on
# /etc/freeswitch hides the one installed above, so the entrypoint seeds an
# empty mount from this copy.
RUN mkdir -p /usr/share/freeswitch \
  && cp -a /etc/freeswitch /usr/share/freeswitch/conf.default
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN \
  addgroup -g ${WORKER_USER_ID} freeswitch \
  && adduser -D -u ${WORKER_USER_ID} -G freeswitch freeswitch \
  && apk --no-cache upgrade \
  && apk add --no-cache \
    ffmpeg-libs \
    glib \
    ldns \
    libjpeg-turbo \
    libnatpmp \
    libpq \
    libuuid \
    libsndfile \
    libsrtp \
    lksctp-tools \
    lua5.3-libs \
    miniupnpc \
    opus \
    tiff \
    x264-libs \
  && tar -xf libs.tar \
  && rm libs.tar \
  # fail the build if any binary or module has unresolved shared libraries
  && for f in /usr/bin/freeswitch /usr/bin/fs_cli /usr/lib/freeswitch/mod/*.so; do \
       if ldd "$f" 2>&1 | grep -q "not found"; then \
         echo "Missing runtime libraries for $f:"; ldd "$f" | grep "not found"; \
         exit 1; \
       fi; \
     done

EXPOSE 8021/tcp
EXPOSE 5060/tcp 5060/udp 5080/tcp 5080/udp
EXPOSE 5061/tcp 5061/udp 5081/tcp 5081/udp
EXPOSE 5066/tcp
EXPOSE 7443/tcp
EXPOSE 8081/tcp 8082/tcp
EXPOSE 64535-65535/udp
EXPOSE 16384-32768/udp

# FreeSWITCH needs a few seconds to start, more if the STUN lookup of the default configuration is slow.
HEALTHCHECK --interval=15s --timeout=5s --start-period=30s \
    CMD  fs_cli -x status | grep -q ^UP || exit 1

# USER freeswitch
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/usr/bin/freeswitch"]
