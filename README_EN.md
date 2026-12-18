# DewSpace

[简体中文](README.md) · English

Press **⇧⌘Space** to open apps, visit websites, search the web or translate selected text on your Mac.

[Download for macOS](https://github.com/deweyou/dewspace/releases/latest) · [Release notes](CHANGELOG.md) · [Calculations and conversions](#calculations-and-conversions)

<img src="docs/images/search-en.png" width="640" alt="Search for Safari and choose to open the app, translate or search the web">

## Getting started

1. On an Apple silicon Mac running macOS 26 or later, open the downloaded DMG and drag DewSpace to Applications.
2. Open DewSpace and press **Shift + Command + Space** to bring up the search field.
3. Type `Safari` and press Return to open the browser. Bring up DewSpace again, type `/settings` and press Return to customize the shortcut and other preferences.

## Apps and web search

| Task | Try typing | Action |
| --- | --- | --- |
| Open an app | `Safari` | Press Return. A green dot means the app is running. |
| Search Chinese app names | `终端`, `zhongduan` or `zd` | All three find Terminal when its display name is 终端. |
| Visit a website | `github.com` | Choose the URL result. For local services, include the scheme as in `http://localhost:3000`. |
| Search the web | `weekend trips` | Select web search with the arrow keys and press Return. |
| Browse commands | `/` | Choose a command. Edit aliases in Settings → Commands. |

Want to launch Safari with `sf`? Find Safari in Settings → Applications, click the controls on the right, add `sf` as a search alias and save. You can also add missing apps here.

In Settings → Web Search, choose a browser and a search engine from Google, Bing, Baidu and DuckDuckGo.

## Translation

Type `/tr 早上好` and press Return to translate. Press Return again to copy the translation and close the window. To copy it and keep the window open, press **⌘C** with no text selected in the input field.

- **Translate a selection.** Enable “Use selected text on shortcut” in Settings → Permissions and grant Accessibility access when prompted. Select text in another app, invoke DewSpace and choose Translate.
- **Set the target language.** Choose two preferred languages in Settings → Translation. Text in the first language translates into the second. Other languages translate into the first.
- **Prepare for offline use.** DewSpace tries online translation first and may send the source text to Google or Youdao. Download Apple language packs under Settings → Translation → Manage languages for offline use.

| Translation shortcut | Action |
| --- | --- |
| ⌘E | Compare the original and translation. Press Esc to go back. |
| ⌘S / ⇧⌘S | Read the original / translation aloud. Repeat to stop. |
| Delete | Return to search when the input field is empty. |

## Calculations and conversions

> These features are available in the development build and are not included in version 0.2.0. Screenshots show the development build.

Type any example below into the search field. With the result selected, press Return or click Copy to copy the main value.

### Calculator

| Input | Result |
| --- | --- |
| `128 * 3 + 56` | 440 |
| `100 times 3` or `100乘以3` | 300 |
| `15% of 200` or `200的15%` | 30 |
| `200+15%` | 230 |
| `200-15%` | 170 |
| `2^10` | 1024 |
| `sqrt(144)` | 12 |
| `5!` | 120 |
| `17 mod 5` | 2 |
| `log10(100)` | 2 |
| `sin(30°)` or `sin(pi/6)` | 0.5 |

Use digits in both English and Chinese expressions. Powers take integer exponents. Trigonometric functions use radians by default. Add `°` for degrees.

### Unit conversion

Enter a value and unit for a default conversion, or specify a target unit. Capitalization matters for data rates and power.

| Input | Result |
| --- | --- |
| `100 km to miles` | 62.13712 mi |
| `100斤` | 50 kg |
| `30 °C to °F` | 86 °F |
| `1 GB` | 1000 MB |
| `1 GiB` | 1024 MiB |
| `100 Mbps` | 12.5 MB/s |
| `1 mW` | 0.001 W |
| `1 MW` | 1000 kW |

Supported quantities include length, mass, temperature, area, volume, time, storage, speed, data rate, angle, pressure, energy, power, frequency, voltage, current and force.

### Currency conversion

Choose your home currency in Settings → General → Home currency. It follows your Mac’s region by default.

| Input | Conversion |
| --- | --- |
| `100 USD` or `$100` | With CNY as your home currency, convert 100 US dollars to yuan. |
| `100 EUR to JPY` | Convert euros to yen regardless of your home currency. |
| `USD/CNY` | See the value of one US dollar in yuan. |

Without a target, foreign currencies convert to your home currency and your home currency converts to USD. If USD is your home currency, `100 USD` converts to CNY. DewSpace treats `¥` as CNY. Use `JPY` for yen.

DewSpace fetches reference rates from [Frankfurter](https://frankfurter.dev/) without sending the amount you enter. Once cached rates are six hours old, the next conversion triggers a refresh. Offline, check the date shown with the cached rate.

### Timestamps, dates and time zones

For a meeting across time zones, include the date and both cities so daylight saving rules apply for that day. At 9 am on December 18 in Beijing, it’s still 8 pm the previous evening in New York.

<img src="docs/images/time-en.png" width="640" alt="2026-12-18 09:00 Beijing to New York gives 2026-12-17 20:00:00">

When no time zone is specified, DewSpace uses your Mac’s local time zone. These examples assume Beijing time.

| Input | Result |
| --- | --- |
| `timestamp` | Current Unix timestamp in seconds |
| `1704067200` | 2024-01-01 08:00:00 |
| `1704067200123` | 2024-01-01 08:00:00.123 |
| `2024-01-01T00:00:00Z` | 1704067200 |
| `2024-02-09 to YYYYMMDD` | 20240209 |
| `2024-02-28 + 1 day` | 2024-02-29 |
| `2024-03-01 - 1 day` | 2024-02-29 |
| `2024-02-28 to 2024-03-01` | 2 days |
| `time in London` | Current time in London |
| `2026-12-18 09:00 Beijing to New York` | 2026-12-17 20:00:00 |

## Search shortcuts

| Shortcut | Action |
| --- | --- |
| ⇧⌘Space | Open the release build. The development build defaults to ⌃⇧Space. |
| ↑ / ↓ | Move through results. Press ↑ in an empty field to recall earlier queries. |
| Return | Run the selected action. |
| ⌘1–9 | Hold ⌘ to reveal numbers, then press a digit to run that result. |
| Esc | Dismiss the launcher. |

## Development

Install Xcode, Swift 6.2 or later and Python 3.9 or later. Run these commands from the repository root.

```sh
make test
make run
```

`make run` launches DewSpace Dev. It keeps settings, aliases and history separate from the release build. See the [release guide](docs/release.md) for packaging and distribution.

### Website

The website uses Nuxt to generate static pages. Install Node.js 24 and run these commands from the repository root.

```sh
cd website
npm ci
npm run generate
npm test
npm run preview
```

Open the [local preview](http://127.0.0.1:4381/). The guides and changelogs come from the two README files and `CHANGELOG.md`. Regenerate after edits. The static output is in `website/.output/public`.
