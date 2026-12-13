# Third-party software and content

This repository holds only the glue that runs the game in containers, under the MIT license (`LICENSE`). The
images built from it contain the work of others, under the licenses below. This file is copied into both images as `/opt/soldat/THIRD-PARTY.md`.

## OpenSoldat (the game client and the dedicated server)

<https://github.com/opensoldat/opensoldat>, MIT license. The binaries are the unmodified `continuous` release build
pinned in the `Dockerfile`.

> The MIT License (MIT)
>
> Copyright 2001-2020 Transhuman Design
> Copyright 2020-2023 OpenSoldat contributors
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
> documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
> rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
> permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of
> the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
> WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
> OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## OpenSoldat base content (maps, graphics, sounds: `soldat.smod`)

<https://github.com/opensoldat/base>, by its authors as credited in that repository, licensed under the
[Creative Commons Attribution 4.0 International license](https://creativecommons.org/licenses/by/4.0/). It is
included unmodified, as packed in the OpenSoldat release.

## Selkies base image (the client image only)

The client image is built on <https://github.com/linuxserver/docker-baseimage-selkies> by LinuxServer.io, GPL-3.0,
whose source is that repository. It carries [Selkies](https://github.com/selkies-project/selkies) (MPL-2.0), which
streams the game to the browser, and a Debian system whose packages keep their own licenses under
`/usr/share/doc/*/copyright` in the image.

## Debian (the server image)

The server image is built on the official `debian` image; each package's license is under
`/usr/share/doc/*/copyright` in the image.
