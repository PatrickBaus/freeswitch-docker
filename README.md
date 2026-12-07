[![GitHub release](https://img.shields.io/github/release/PatrickBaus/freeswitch-docker.svg)](https://github.com/PatrickBaus/freeswitch-docker/releases/latest)
[![CI](https://github.com/PatrickBaus/freeswitch-docker/actions/workflows/ci.yml/badge.svg)](https://github.com/PatrickBaus/freeswitch-docker/actions/workflows/ci.yml)
[![Update dependencies](https://github.com/PatrickBaus/freeswitch-docker/actions/workflows/update_dependencies.yml/badge.svg)](https://github.com/PatrickBaus/freeswitch-docker/actions/workflows/update_dependencies.yml)
[![License: GPL v3](https://img.shields.io/badge/License-GPL%20v3-blue.svg)](LICENSE)
[![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=flat&logo=docker&logoColor=white)](https://github.com/PatrickBaus/freeswitch-docker/pkgs/container/freeswitch-docker)
# FreeSWITCH Docker container
This is an unofficial Docker container for [FreeSWITCH](https://signalwire.com/freeswitch). There currently is no official Docker container using [Alpine Linux](https://alpinelinux.org/) available from SignalWire. The official container [safarov/freeswitch](https://hub.docker.com/r/safarov/freeswitch) is based on Debian.

## Contents
- [Introduction](#introduction)
- [Installation](#installation)
- [Versioning](#versioning)
- [Authors](#authors)
- [License](#license)

## Introduction
This Docker container is based on [Alpine Linux](https://alpinelinux.org/) instead of the Debian base image used by the [example Dockerfiles](https://github.com/signalwire/freeswitch#build-from-source). The container includes `mod_signalwire`, built against [libks2](https://github.com/signalwire/libks) and the [SignalWire C client](https://github.com/signalwire/signalwire-c) (both compiled from source), as well as `mod_av` with H.264 support via FFmpeg and x264.

Note that building a module does not load it. Make sure `mod_signalwire` is listed in `autoload_configs/modules.conf.xml` if you want to use it, and provision it with your SignalWire credentials as described in the [FreeSWITCH documentation](https://developer.signalwire.com/freeswitch/).

## Installation
The container requires a data volume to store the configuration. [FreeSWITCH](https://signalwire.com/freeswitch) also requires port forwarding of (possibly) a large number of ports. The ports required can be found in the [FreeSWITCH documentation](https://developer.signalwire.com/freeswitch/FreeSWITCH-Explained/Networking/Firewall_1048908/), but due to the nature of RTP, the large number of required ports poses an [issue with Docker](https://github.com/moby/moby/issues/11185). It is therefore recommended to use `host` networking mode with this image.

The container can be started via Docker using the following command, but it is recommended to use [Docker Compose](https://docs.docker.com/compose/) instead.

#### Docker
```bash
docker run -d --net=host --cap-add SYS_NICE -v $(pwd)/configuration:/etc/freeswitch ghcr.io/patrickbaus/freeswitch-docker
```

The `SYS_NICE` capability allows [FreeSWITCH](https://signalwire.com/freeswitch) to adjust its niceness to improve real-time functionality.

#### Docker compose
An example [docker-compose.yml](docker-compose.yml) file can be found in the repository and below.

```yaml
services:
  freeswitch:
    image: ghcr.io/patrickbaus/freeswitch-docker
    container_name: freeswitch
    restart: always
    cap_add:  # Enable RT features
      - SYS_NICE
    network_mode: "host"
    volumes:
      - '/mnt/docker/freeswitch/configs/:/etc/freeswitch/'
      - '/mnt/docker/freeswitch/logs/:/var/log/freeswitch/'
```

This compose file mounts two volumes into the container, one for the logs and the other for the config files. It also uses `host` mode for networking and enables `SYS_NICE` capabilities.

## Versioning
Releases are tagged with the [FreeSWITCH release](https://github.com/signalwire/freeswitch/releases) they ship, e.g. `v1.11.4`. If the image is rebuilt for the same FreeSWITCH version, for example for a new Alpine base image, updated libraries or other security updates, the release gets a [PEP 440](https://peps.python.org/pep-0440/#post-releases) post-release number: `v1.11.4.post1`, `v1.11.4.post2` and so on.

Each release is published with these image tags (without the `v` prefix):

| Image tag | Points to |
|---|---|
| `1.11.4.post1` | exactly this release |
| `1.11.4` | the newest build of FreeSWITCH 1.11.4, including its post-releases |
| `1.11` | the newest release of FreeSWITCH 1.11 |
| `1` | the newest release of FreeSWITCH 1 |
| `latest` | the newest release |
| `master` | the current state of the `master` branch, not a release |

To pick up security updates of the image without changing the FreeSWITCH version, use the `X.Y.Z` tag. To pin one exact build, use the full release tag or the image digest.

For available versions, see the [tags](../../tags) of this repository.

## Authors
* **Patrick Baus** - *Initial work* - [PatrickBaus](https://github.com/PatrickBaus)

## License
This project is licensed under the GPL v3 license - see the [LICENSE](LICENSE) file for details.
