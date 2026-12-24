import { describe, expect, it } from 'vitest'
import { parseMesh } from '../src/mesh'

function createMeshWithMarkers(markerCount: number) {
  const baseOffset = 0x4e + markerCount * 112
  const payloadSize = 179
  const raw = new Uint8Array(baseOffset + 12 + payloadSize)
  const view = new DataView(raw.buffer)
  view.setInt32(0, 0x20, true)
  view.setInt32(0x4a, markerCount, true)
  view.setInt32(baseOffset, 0, true)
  view.setInt32(baseOffset + 4, payloadSize, true)
  view.setInt32(baseOffset + 8, payloadSize, true)
  return raw.buffer
}

describe('parseMesh marker payloads', () => {
  for (const markerCount of [0, 5, 6]) {
    it(`reads the payload after ${markerCount} markers`, () => {
      const mesh = parseMesh(createMeshWithMarkers(markerCount))
      expect(mesh.version).toBe(0x20)
      expect(mesh.positions).toHaveLength(0)
      expect(mesh.indices).toHaveLength(0)
    })
  }

  it('rejects a negative marker count', () => {
    const raw = createMeshWithMarkers(0)
    new DataView(raw).setInt32(0x4a, -1, true)
    expect(() => parseMesh(raw)).toThrow('模型标记数量无效')
  })
})
