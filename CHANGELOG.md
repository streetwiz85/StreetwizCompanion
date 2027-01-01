# Changelog

## 0.3.0 · 2027-01-01

- Request raid information on entering the world, after a boss kill and with /swcomp.
- Record saved raids, server reset times and reported encounter states per character.
- Keep the previous raid snapshot when the API is unavailable. Skip hidden encounter details.

## 0.2.0 · 2026-12-31

- Save active quest objectives and completion flags when available.
- Preserve the last valid log on partial reads and replace its progress on a successful scan.
- Report objective and ready counts with /swcomp. Existing reputation data is preserved.

## 0.1.0 · 2026-12-30

- Capture reputation standings and active quest IDs separately for each character.
- Refresh on entering the world, reputation changes, quest updates and logout.
- Combine rapid updates into one scan and skip unavailable API values.
- Report local counts with `/swcomp`.
