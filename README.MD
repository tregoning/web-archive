# Website Archiver

`archive-site.sh` creates high fidelity website archives using [Browsertrix Crawler](https://crawler.docs.browsertrix.com/).

Each archived page is stored as a portable WACZ file containing the page and the resources loaded by the browser, including HTML, CSS, JavaScript, images, fonts, and other network responses.

## Requirements

- macOS or Linux
- Bash
- [Docker](https://docs.docker.com/get-docker/)
- Docker must be running before starting a capture

## Setup

Download [archive-site.sh](web-archive.sh), then make it executable:

```bash
chmod +x web-archive.sh
```

The script downloads the Browsertrix Docker image automatically the first time it runs. It also checks for newer versions on subsequent runs.

## Archive a page

Pass the URL as the first argument:

```bash
./web-archive.sh \
  "https://v1.benbarry.com/project/facebook-analog-research-laboratory"
```

By default, the script archives only the requested page and the resources loaded by that page. It does not follow links to other pages.

## Archive multiple pages

Supply multiple URLs in the same command:

```bash
./web-archive.sh \
  "https://example.com/page-one" \
  "https://example.org/page-two"
```

The Browsertrix image is pulled once, then each URL is captured separately.

## Archive an entire site

Set `CRAWL_SCOPE` to `host` to follow every page on the same host:

```bash
CRAWL_SCOPE=host \
  ./web-archive.sh "https://example.com/"
```

Available Browsertrix scopes include:

| Scope | Behavior |
| --- | --- |
| `page` | Captures only the supplied page. This is the default. |
| `page-spa` | Captures the page and variations addressed through URL fragments. |
| `prefix` | Follows pages beneath the starting URL directory. |
| `host` | Follows pages on the same hostname. |
| `domain` | Follows pages on the domain and its subdomains. |
| `any` | Follows all discovered links, including external websites. Use carefully. |
| `custom` | Uses custom Browsertrix inclusion rules. Additional configuration may be required. |

See the [Browsertrix crawl scope documentation](https://crawler.docs.browsertrix.com/user-guide/crawl-scope/) for complete details.

## Archive location

Archives are stored in `$HOME/web-archives` by default:

```text
~/web-archives/
└── v1.benbarry.com/
    └── project-facebook-analog-research-laboratory/
        └── 2026-07-14T18-30-00Z/
            ├── capture-info.txt
            └── collections/
                └── capture/
                    ├── capture.wacz
                    ├── archive/
                    ├── logs/
                    ├── pages/
                    └── reports/
```

Every capture receives its own UTC timestamp directory. Running the script repeatedly for the same URL therefore preserves every version instead of overwriting the previous capture.

## Change the archive location

Set `ARCHIVE_ROOT` when running the script:

```bash
ARCHIVE_ROOT="/Volumes/Archive/web" \
  ./web-archive.sh "https://example.com/"
```

You can also change the default directly near the top of `archive-site.sh`:

```bash
ARCHIVE_ROOT="${ARCHIVE_ROOT:-$HOME/web-archives}"
```

## Configuration

The script supports the following environment variables:

| Variable | Default | Purpose |
| --- | --- | --- |
| `ARCHIVE_ROOT` | `$HOME/web-archives` | Root directory for all captures. |
| `CRAWL_SCOPE` | `page` | Determines which linked pages Browsertrix follows. |
| `BROWSERTRIX_IMAGE` | `webrecorder/browsertrix-crawler` | Docker image or pinned Browsertrix image tag. |
| `SKIP_IMAGE_PULL` | `0` | Set to `1` to skip checking for a newer Docker image. |

You can combine settings:

```bash
ARCHIVE_ROOT="/Volumes/Archive/web" \
CRAWL_SCOPE=host \
SKIP_IMAGE_PULL=1 \
  ./web-archive.sh "https://example.com/"
```

## Capture contents

Each successful capture includes:

- A portable `capture.wacz` web archive
- Compressed WARC network records
- URL and page indexes
- Extracted page text
- Initial viewport and final full page screenshots
- Crawl logs and reports
- A `capture-info.txt` file containing the original URL, timestamp, scope, and Browsertrix image

Browsertrix automatically runs its default browser behaviors, including scrolling the page, fetching additional resources, starting playable media, and applying supported site specific behaviors.

## Open an archive

Open [ReplayWeb.page](https://replayweb.page/) and select the generated `capture.wacz` file.

The WACZ file is normally located at:

```text
<archive-root>/<hostname>/<page>/<timestamp>/collections/capture/capture.wacz
```

## Pin the Browsertrix version

By default, the script uses the latest Browsertrix Crawler image. For reproducible captures, select a published version:

```bash
BROWSERTRIX_IMAGE="webrecorder/browsertrix-crawler:<version>" \
  ./web-archive.sh "https://example.com/"
```

Replace `<version>` with a published Browsertrix Docker image tag.

## Skip the image update check

To use the Browsertrix image already installed locally:

```bash
SKIP_IMAGE_PULL=1 \
  ./web-archive.sh "https://example.com/"
```

## Limitations

Browsertrix records the resources and server responses encountered during the capture. Features that require new live server responses may not work during replay. Examples can include arbitrary searches, account actions, DRM protected media, CAPTCHA protected content, and interactions that were never exercised during the original capture.

