import type { ClientKind } from './types'

type Row = Record<string, unknown>

/** NetEase repeats names for sparse field overlays (including multiple patches per name). */
export async function loadDefinitions(kind: ClientKind, table: string, read: (name: string) => Promise<File | undefined>) {
  const result = new Map<string, Row>()
  for (const suffix of kind === 'netease' ? ['', '_Netease'] : ['']) {
    const file = await read(table + suffix + '.json')
    if (!file) continue
    let rows: unknown
    try { rows = JSON.parse(await file.text()) } catch (e) { if (!suffix) throw e; continue }
    if (!Array.isArray(rows)) continue
    for (const row of rows) {
      if (typeof row?.name === 'string' && row.name) result.set(row.name, { ...result.get(row.name), ...row })
    }
  }
  return [...result.values()]
}

/** Sky KTX files omit KTXorientation and store rows top-down; fallback must not flip V. */
export function defaultDiffuseFlip() {
  return false
}
