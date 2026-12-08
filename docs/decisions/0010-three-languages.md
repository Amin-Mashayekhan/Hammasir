# 0010 — Three languages: Persian, Arabic, English

Status: accepted, 2026-12-08. The Arabic wording is not yet reviewed by a native speaker.

## Situation

The owner asked for the app in English, Arabic and Persian. Until now it had Persian (the default, and the language the texts are written in first) and English. Arabic, like Persian, is written right to left. Its numbers agree with the counted noun in ways neither Persian nor English do. Arab countries also disagree on digits: Latin digits in the Maghreb and on many Gulf apps, Arabic-Indic digits elsewhere.

## Decision

- **Three text files**: `app_fa.arb` (the template), `app_ar.arb`, `app_en.arb`. A test fails when a key is missing in one of them, a placeholder differs, or an Arabic count lacks one of the six plural forms (zero, one, two, few, many, other).
- **The picker** on the first page and in settings shows `فارسی · العربية · English`. The choice is stored by its code (`fa`, `ar`, `en`).
- **The first language is the device's.** Until a language is stored, the app takes the first of the device's languages, in its order of preference, that it has. If the device has none of the three, the app uses Persian. A language is stored when the user picks one or accepts the first page. After that the stored choice stays, even if the device's language changes. Many phones in Iran are set to English, so many Iranian users will see the first page in English; the language chips are at its top.
- **Digits in Arabic are Latin.** The formatting library (`intl` 0.20) writes numbers for `ar` with Latin digits, and the counts inside the texts go through it. If the app's own distances and times used Arabic-Indic digits, one line could hold both kinds. Persian keeps Persian digits; English keeps Latin ones. Changing Arabic later means one function in `Fmt` plus formatting those counts by hand.
- **Distances and times** in Arabic come from `ArText` in the pure core. That is the counterpart of `FaText`, specified by a hand-written reference table, `lm_core/test/data/guidance_ar.json`. Units are the short `م` and `كم`. Counted words follow Arabic agreement: 1 and 2 are said with the word alone, 3–10 take the plural, 11–99 take the singular, and from 100 on the last two digits decide. After `منذ` ("ago") the dual is genitive.
- **Turn instructions** in Arabic are built by the app, as in Persian, and the routing engine's own sentence is not used. The engine is asked for English and its Arabic is not reliable.
- **Place search** sends `ar` to Nominatim. It sends no language to Photon, which has no Arabic names; places then keep their local name, which is Arabic in Arab countries and Persian in Iran.
- **The font** stays Vazirmatn, which covers Arabic.
- **The permission sentence on iOS and macOS** and the start-up failure page carry all three languages, because they are shown outside the translated texts.

## Consequences

- Every new sentence needs three translations. The key and plural checks catch a missing one; a wrong one is caught only by a reader.
- Arabic sentences are often longer than Persian ones. The layout tests walk every screen in all three languages on a small phone with text at twice its size and in a desktop window.
- Arabic readers who expect Arabic-Indic digits see Latin ones.

## Not checked

- No native Arabic speaker has read the texts or the guidance table. An independent agent reviewed them; what it found and what was done is in `docs/PROGRESS.md`.
- Arabic was not seen running in a browser or on a device. The tests check the texts, the direction (right to left) and that everything fits; they do not check how the glyphs are shaped.
