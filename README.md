# Network Speed Rows (org.tenax.netspeed)

A panel widget that shows the download and upload rate as two stacked rows of
numbers, one above the other.

## Why not the stock widget

The Plasma "Network Speed" preset with the *Color Grid* face draws each sensor
as a fixed-width box and centres the value with `fontSizeMode: Text.Fit` and a
6 pt floor, without clipping. A value like `44,5 KiB` is wider than the box at
6 pt, so it spills over the neighbouring box and out of the widget. The face
also refuses to stack two rows in a horizontal panel unless the panel is at
least `2 × gridUnit` thick. This widget has neither constraint: the two rows are
its only layout, and the width is measured from the widest plausible string with
the same font the values use.

## How it reads the numbers

`contents/scripts/net-speed-sample` prints one JSON line per poll with the
default routes (`/proc/net/route`), the byte counters per interface
(`/proc/net/dev`, `lo` excluded) and the timestamp of the read (`now`, ms). QML
keeps the previous sample, divides the delta by the difference of the helper's
timestamps (not by arrival time, which carries the helper's spawn latency) and
formats the result — the arithmetic lives in `contents/js/rate.js` and is
covered by `contents/tests/tst_rate.js`.

`XMLHttpRequest` is not used: Plasma blocks `file://` reads unless
`QML_XHR_ALLOW_FILE_READ=1`, and setting it would affect every widget in the
session.

## Settings

- **Update every** — 1, 2 or 5 seconds (1 s is the executable engine's floor).
- **Interface** — *Automatic (default route)* or one specific interface. There is
  no "sum everything" mode on purpose: VPN and container traffic would be
  counted twice.
- **Unit** — *Automatic* (binary ladder KiB/s → MiB/s → GiB/s) or a fixed unit:
  B/s, KiB/s, MiB/s, GiB/s, KB/s, MB/s, GB/s, kbps, Mbps, Gbps. Fixed units
  convert without rescaling; bit units are decimal (1 Mbps = 125 000 B/s).
- **Marker** — none, arrows `↓ ↑` (default) or letters `D U`, drawn after the
  value in the speedtest.net accent colours (teal `#00c8b3` for download, violet
  `#9d5cf5` for upload), with a 1 px rule of the same colour under each row.
- **Top row** — *Download* (default) or *Upload*; the marker and colour travel
  with the value, in the panel and in the popup.

## Install

```sh
./dev.sh validate        # lint + unit tests + throwaway package install
./dev.sh install         # installs for the user and reloads Plasma Shell
```

Then add it to a panel: right click the panel → *Edit Panel* → *Add Widgets* →
"Network Speed Rows". `./dev.sh upgrade` re-installs and reloads after an edit.
