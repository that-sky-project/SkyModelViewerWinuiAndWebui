#!/usr/bin/env node
// Capture the six README WebUI preview screenshots with a local Sky installation.
// Default output: temp/screenshot/auto
// Use --replace to move existing images from the output directory over docs/images/preview (no capture).
import { spawn } from 'node:child_process'
import { createRequire } from 'node:module'
import { existsSync, readdirSync } from 'node:fs'
import { copyFile, mkdir, readFile, readdir, stat, unlink } from 'node:fs/promises'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const repoRoot = resolve(here, '..', '..')
const webRoot = join(repoRoot, 'SkyModel.Webui')
const defaultOut = join(repoRoot, 'temp', 'screenshot', 'auto')
const docsPreviewDir = join(repoRoot, 'docs', 'images', 'preview')
const devUrl = 'http://127.0.0.1:62019/'

const scenes = [
  { slug: 'owl-hair', search: 'hair_ap05', model: 'Hair_AP05Director_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm', mode: 'white', arrows: false, zoom: 1.5, viewport: { width: 1440, height: 1120 } },
  { slug: 'sunflower-pot', search: 'sunfl', model: 'CharSkyKid_Prop_Sunflower', mode: 'color', arrows: false, zoom: 1.55, viewport: { width: 1400, height: 1120 } },
  { slug: 'kizunaai-tv', search: 'kizu', model: 'Prop_KizunaAiTVBorder_CompOcc', mode: 'wire', arrows: false, zoom: 1.45, viewport: { width: 1440, height: 1120 } },
  { slug: 'rainbow-cape', search: 'rainbow', model: 'Wing_RainbowLight_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm', mode: 'triple-x', arrows: false, zoom: 1.7, viewport: { width: 2360, height: 1120 } },
  { slug: 'deer-head', search: 'deer', model: 'Mask_AP02Deer_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm', mode: 'triple-y', arrows: false, zoom: 2.0, viewport: { width: 1520, height: 1160 } },
  { slug: 'icons', search: 'Body_AP05DancerPants', model: 'Body_AP05DancerPants_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm', mode: 'triple-x', arrows: true, onlyIcons: true, openIcons: true, clearSearch: true, zoom: 1.25, viewport: { width: 2040, height: 1040 } },
]

function parseArgs(argv) {
  const args = { out: defaultOut, replace: false, only: [], all: false, listScenes: false, headed: false, skyRoot: undefined, url: devUrl, playwright: process.env.PLAYWRIGHT_MODULE, browser: process.env.CHROMIUM_EXE }
  let i = 0
  const takeValue = (name) => {
    const value = argv[++i]
    if (!value || value.startsWith('--')) throw new Error(`Missing value for ${name}`)
    return value
  }
  for (; i < argv.length; i++) {
    const arg = argv[i]
    if (arg === '--replace') args.replace = true
    else if (arg === '--headed') args.headed = true
    else if (arg === '--all') args.all = true
    else if (arg === '--list' || arg === '--list-scenes') args.listScenes = true
    else if (arg === '--only' || arg === '--scene') {
      args.only.push(...takeValue(arg).split(',').map(v => v.trim()).filter(Boolean))
    }
    else if (arg === '--out') args.out = resolve(takeValue(arg))
    else if (arg === '--sky-root') args.skyRoot = resolve(takeValue(arg))
    else if (arg === '--url') args.url = takeValue(arg)
    else if (arg === '--playwright') args.playwright = takeValue(arg)
    else if (arg === '--browser') args.browser = takeValue(arg)
    else if (arg === '--help' || arg === '-h') {
      console.log(`Usage: node scripts/screenshot/capture-webui.mjs [options]
  (no --only)           Capture all scenes (default)
  --only <slug,...>     Capture only listed scenes; repeatable
  --scene <slug,...>    Alias of --only
  --all                 Explicitly capture all scenes
  --list, --list-scenes List available scene slugs and exit
  --sky-root <dir>      Sky installation (Steam or NetEase); defaults to AGENTS.LOCAL.md Steam path
  --out <dir>           Output directory; default: temp/screenshot/auto
  --replace             Move existing images from the output directory over docs/images/preview (no capture)
  --headed              Run Chromium with a visible window
  --url <url>           Reuse an existing WebUI dev server; otherwise starts one
  --playwright <path>   Path to playwright/playwright-core module (or PLAYWRIGHT_MODULE)
  --browser <exe>       Chromium/Chrome executable (or CHROMIUM_EXE)
Available scenes: ${scenes.map(s => s.slug).join(', ')}`)
      process.exit(0)
    } else throw new Error(`Unknown argument: ${arg}`)
  }
  return args
}

async function defaultSkyRoot() {
  try {
    const text = await readFile(join(repoRoot, 'AGENTS.LOCAL.md'), 'utf8')
    const match = /#\s*光遇国际服路径[\s\S]*?```(?:text)?\s*([^\r\n`]+)[\s\S]*?```/i.exec(text)
    if (match?.[1]?.trim()) return match[1].trim()
  } catch { /* optional local config */ }
  return undefined
}

function loadPlaywright(modulePath) {
  const require = createRequire(import.meta.url)
  const candidates = []
  if (modulePath) candidates.push(resolve(modulePath))
  candidates.push('playwright-core', 'playwright')
  for (const candidate of candidates) {
    try {
      const loaded = require(candidate)
      if (loaded?.chromium) return loaded
    } catch { /* try next */ }
  }
  // Fall back to locally registered playwright-core links on this machine.
  try {
    const linksDir = 'D:/cache/ms-playwright/.links'
    for (const name of require('node:fs').readdirSync(linksDir)) {
      const target = require('node:fs').readFileSync(join(linksDir, name), 'utf8').trim()
      if (!target.endsWith('playwright-core')) continue
      try {
        const loaded = require(target)
        if (loaded?.chromium) return loaded
      } catch { /* try next */ }
    }
  } catch { /* optional */ }
  throw new Error('Playwright module not found. Set PLAYWRIGHT_MODULE or pass --playwright.')
}

function findChromium(explicit) {
  const candidates = []
  if (explicit) candidates.push(explicit)
  try {
    for (const dir of readdirSync('D:/cache/ms-playwright')) {
      if (!dir.startsWith('chromium-')) continue
      candidates.push(join('D:/cache/ms-playwright', dir, 'chrome-win64', 'chrome.exe'))
    }
  } catch { /* optional */ }
  for (const candidate of candidates) if (candidate && existsSync(candidate)) return candidate
  return undefined
}

async function isServerReady(url) {
  try {
    const response = await fetch(new URL('__sky-debug/config', url), { signal: AbortSignal.timeout(900) })
    return response.ok && (response.headers.get('content-type') || '').includes('application/json')
  } catch { return false }
}

async function ensureDevServer(url) {
  if (await isServerReady(url)) return undefined
  console.log('Starting WebUI dev server...')
  const child = process.platform === 'win32'
    ? spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c', 'npm run dev'], { cwd: webRoot, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true })
    : spawn('npm', ['run', 'dev'], { cwd: webRoot, stdio: ['ignore', 'pipe', 'pipe'] })
  let output = ''
  child.stdout.on('data', chunk => { output += chunk; process.stdout.write(chunk) })
  child.stderr.on('data', chunk => { output += chunk; process.stderr.write(chunk) })
  const deadline = Date.now() + 120000
  while (Date.now() < deadline) {
    if (child.exitCode !== null) throw new Error(`WebUI dev server exited early:\n${output}`)
    if (await isServerReady(url)) return child
    await new Promise(resolve => setTimeout(resolve, 500))
  }
  child.kill()
  throw new Error(`Timed out waiting for WebUI dev server at ${url}`)
}

function stopDevServer(child) {
  if (!child || child.exitCode !== null) return
  if (process.platform === 'win32') {
    try { spawn('taskkill', ['/pid', String(child.pid), '/T', '/F'], { stdio: 'ignore', windowsHide: true }) } catch { child.kill() }
  } else child.kill()
}

function resultFile(slug) {
  return `preview.webui.threejs.webgl.${slug}.png`
}

async function waitForIdle(page, timeout = 180000) {
  await page.waitForTimeout(150)
  await page.waitForFunction(() => {
    const list = document.querySelector('#list')
    const choose = document.querySelector('#choose')
    const stage = document.querySelector('#stage-loading')
    return Boolean(list && choose && !list.inert && list.getAttribute('aria-busy') !== 'true' && !choose.disabled && stage?.hidden)
  }, { timeout })
  await page.waitForTimeout(700)
}

async function zoomPreview(page, zoom) {
  if (!zoom || Math.abs(zoom - 1) < 0.001) return
  // OrbitControls scales the orbit radius by 0.95 ** (abs(deltaY) * 0.01) per wheel event.
  const wheelDelta = Math.round(Math.log(zoom) / -Math.log(0.95) * 100)
  await page.evaluate(({ delta }) => {
    const canvas = document.querySelector('#stage canvas')
    if (!canvas) throw new Error('WebUI preview canvas not found.')
    const rect = canvas.getBoundingClientRect()
    canvas.dispatchEvent(new WheelEvent('wheel', {
      deltaY: -delta,
      deltaMode: 0,
      clientX: rect.left + rect.width / 2,
      clientY: rect.top + rect.height / 2,
      bubbles: true,
      cancelable: true,
    }))
  }, { delta: wheelDelta })
  await page.waitForTimeout(600)
}

async function main() {
  const args = parseArgs(process.argv.slice(2))
  if (args.listScenes) {
    console.log('Available scenes (default: all):')
    for (const scene of scenes) {
      console.log(`  ${scene.slug.padEnd(16)} ${scene.mode.padEnd(8)} search=${JSON.stringify(scene.search)} model=${scene.model}`)
    }
    return
  }
  if (args.all && args.only.length) throw new Error('Use either --all or --only/--scene, not both.')
  const availableSlugs = scenes.map(s => s.slug)
  const unknown = [...new Set(args.only.filter(slug => !availableSlugs.includes(slug)))]
  if (unknown.length) throw new Error(`Unknown scene(s): ${unknown.join(', ')}. Available: ${availableSlugs.join(', ')}`)
  const wanted = new Set(args.only)
  const selected = args.all || wanted.size === 0 ? scenes : scenes.filter(s => wanted.has(s.slug))
  if (!selected.length) throw new Error(`No matching scenes. Available: ${availableSlugs.join(', ')}`)
  if (args.replace) {
    await mkdir(docsPreviewDir, { recursive: true })
    let replaced = 0
    for (const scene of selected) {
      const file = resultFile(scene.slug)
      const source = join(args.out, file)
      const target = join(docsPreviewDir, file)
      if (!existsSync(source)) {
        console.log(`Missing image: ${file} (${scene.slug})`)
        continue
      }
      await copyFile(source, target)
      await unlink(source)
      replaced++
      console.log(`Replaced ${file}`)
    }
    console.log(`Replaced ${replaced}/${selected.length} images.`)
    if (replaced === 0) console.log(`No images were replaced: all requested files are missing from ${args.out}`)
    return
  }
  const skyRoot = args.skyRoot ?? await defaultSkyRoot()
  if (!skyRoot || !existsSync(skyRoot)) throw new Error(`Sky root not found. Pass --sky-root <dir>. Tried: ${skyRoot}`)
  const rootName = skyRoot.replace(/[\\/]+$/, '').split(/[\\/]/).pop() || 'Sky'
  const outDir = args.out
  await mkdir(outDir, { recursive: true })

  const devServer = await ensureDevServer(args.url)
  const { chromium } = loadPlaywright(args.playwright)
  const executablePath = findChromium(args.browser)
  console.log(`Using Sky root: ${skyRoot}`)
  if (executablePath) console.log(`Using Chromium: ${executablePath}`)
  const browser = await chromium.launch({
    headless: !args.headed,
    ...(executablePath ? { executablePath } : {}),
    args: ['--enable-webgl', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  })
  try {
    const context = await browser.newContext({ viewport: selected[0].viewport, deviceScaleFactor: 1 })
    const page = await context.newPage()
    page.on('pageerror', error => console.error('Page error:', error))
    page.on('console', message => { if (message.type() === 'error') console.error('Console error:', message.text()) })

    const toPosix = value => value.replaceAll('\\', '/').replace(/^\/+/, '')
    const resolveInsideRoot = relative => {
      const clean = toPosix(relative)
      const full = resolve(skyRoot, clean)
      const base = resolve(skyRoot)
      if (full !== base && !full.startsWith(base + '\\') && !full.startsWith(base + '/')) throw new Error(`Path escapes Sky root: ${relative}`)
      return full
    }
    const fileCache = new Map()
    await page.exposeFunction('__skyKind', async relative => {
      try {
        const info = await stat(resolveInsideRoot(relative))
        return info.isDirectory() ? 'directory' : 'file'
      } catch { return null }
    })
    await page.exposeFunction('__skyListDir', async relative => {
      try {
        const entries = await readdir(resolveInsideRoot(relative), { withFileTypes: true })
        return entries.map(entry => ({ name: entry.name, kind: entry.isDirectory() ? 'directory' : 'file' }))
      } catch { return [] }
    })
    await page.exposeFunction('__skyReadFile', async relative => {
      if (fileCache.has(relative)) return fileCache.get(relative)
      const buffer = await readFile(resolveInsideRoot(relative))
      const base64 = buffer.toString('base64')
      if (buffer.length <= 32 * 1024 * 1024) fileCache.set(relative, base64)
      return base64
    })
    await page.addInitScript(({ rootName: root }) => {
      localStorage.setItem('sky-model-viewer-theme', 'dark')
      localStorage.setItem('sky-model-viewer-locale', 'zh-CN')
      localStorage.setItem('sky-model-viewer-font', 'design')
      localStorage.setItem('sky-model-viewer-browser-compat-dismissed', 'true')
      localStorage.setItem('sky-model-viewer-auto-load', 'false')
      localStorage.setItem('sky-model-viewer-auto-render', 'true')
      localStorage.setItem('sky-model-viewer-only-icons', 'false')
      localStorage.setItem('sky-model-viewer-page-size', '100')

      const joinPath = (base, name) => base ? `${base}/${name}` : name
      const decodeBase64 = value => Uint8Array.from(atob(value), char => char.charCodeAt(0))
      class FakeFileHandle {
        constructor(path, name) { this.kind = 'file'; this.name = name; this.__path = path }
        async getFile() {
          const bytes = decodeBase64(await window.__skyReadFile(this.__path))
          return new File([bytes], this.name, { lastModified: Date.now() })
        }
      }
      class FakeDirectoryHandle {
        constructor(path, name) { this.kind = 'directory'; this.name = name; this.__path = path }
        async queryPermission() { return 'granted' }
        async requestPermission() { return 'granted' }
        async getDirectoryHandle(name) {
          const path = joinPath(this.__path, name)
          if (await window.__skyKind(path) !== 'directory') throw new DOMException(`Directory not found: ${name}`, 'NotFoundError')
          return new FakeDirectoryHandle(path, name)
        }
        async getFileHandle(name) {
          const path = joinPath(this.__path, name)
          if (await window.__skyKind(path) !== 'file') throw new DOMException(`File not found: ${name}`, 'NotFoundError')
          return new FakeFileHandle(path, name)
        }
        async *entries() {
          for (const entry of await window.__skyListDir(this.__path)) {
            const path = joinPath(this.__path, entry.name)
            yield [entry.name, entry.kind === 'directory' ? new FakeDirectoryHandle(path, entry.name) : new FakeFileHandle(path, entry.name)]
          }
        }
      }
      window.showDirectoryPicker = async () => new FakeDirectoryHandle('', root)
    }, { rootName })

    await page.goto(args.url, { waitUntil: 'domcontentloaded' })
    await page.waitForSelector('#choose')
    console.log('Selecting Sky installation through in-page directory handle...')
    await page.click('#choose')
    await page.waitForFunction(() => {
      const list = document.querySelector('#list')
      const choose = document.querySelector('#choose')
      return Boolean(list && !list.inert && list.getAttribute('aria-busy') !== 'true' && !choose?.disabled && list.querySelectorAll('.mesh').length > 0)
    }, { timeout: 300000 })
    await waitForIdle(page, 300000)
    console.log('Index ready:', await page.locator('#count').textContent())

    for (const scene of selected) {
      console.log(`Capturing ${scene.slug}...`)
      await page.setViewportSize(scene.viewport)
      await page.evaluate(({ arrows, onlyIcons, openIcons }) => {
        const arrow = document.querySelector('#show-arrows')
        if (arrow && arrow.checked !== arrows) {
          arrow.checked = arrows
          arrow.dispatchEvent(new Event('change', { bubbles: true }))
        }
        if (!openIcons) {
          const close = document.querySelector('#icon-close')
          const panel = document.querySelector('#icon-panel')
          if (panel && !panel.hidden) close?.click()
        }
        const only = document.querySelector('#only-icons')
        if (only && !only.disabled && only.checked !== Boolean(onlyIcons)) {
          only.checked = Boolean(onlyIcons)
          only.dispatchEvent(new Event('change', { bubbles: true }))
        }
      }, { arrows: scene.arrows, onlyIcons: scene.onlyIcons, openIcons: scene.openIcons })
      await page.waitForTimeout(250)

      if (scene.openIcons) {
        await page.waitForFunction(() => {
          const only = document.querySelector('#only-icons')
          const icons = document.querySelector('#icons')
          return Boolean(only && !only.disabled && icons && !icons.disabled)
        }, { timeout: 300000 })
      }

      await page.fill('#filter', scene.search)
      await page.waitForFunction(({ model }) => {
        return [...document.querySelectorAll('#list .mesh')].some(button => button.querySelector('strong')?.textContent === model)
      }, { model: scene.model }, { timeout: 30000 })
      await page.evaluate(({ model }) => {
        const button = [...document.querySelectorAll('#list .mesh')].find(item => item.querySelector('strong')?.textContent === model)
        button?.click()
      }, { model: scene.model })
      await waitForIdle(page, 180000)
      await page.click(`[data-mode="${scene.mode}"]`)
      await waitForIdle(page, 180000)
      await page.waitForFunction(({ model }) => document.querySelector('#title')?.textContent === model, { model: scene.model }, { timeout: 30000 })
      await zoomPreview(page, scene.zoom)

      if (scene.clearSearch) {
        await page.fill('#filter', '')
        await page.waitForTimeout(500)
      }

      if (scene.openIcons) {
        await page.evaluate(() => {
          const panel = document.querySelector('#icon-panel')
          if (!panel || panel.hidden) document.querySelector('#icons')?.click()
        })
        await page.waitForFunction(() => {
          const panel = document.querySelector('#icon-panel')
          const status = document.querySelector('#icon-status')?.textContent || ''
          return Boolean(panel && !panel.hidden && document.querySelectorAll('#icon-grid .icon-card').length > 0 && !status.includes('正在'))
        }, { timeout: 180000 })
        await page.evaluate(() => {
          const input = document.querySelector('#icon-filter')
          if (input) input.value = ''
          localStorage.setItem('sky-model-viewer-only-icons', 'true')
        })
        await page.waitForTimeout(1500)
      }

      await page.waitForFunction(() => document.querySelector('#notification')?.hidden, { timeout: 9000 }).catch(() => {})
      await page.waitForTimeout(300)
      const outputPath = join(outDir, resultFile(scene.slug))
      await page.screenshot({ path: outputPath, animations: 'disabled' })
      console.log(`Saved ${outputPath}`)
    }

  } finally {
    await browser.close()
    stopDevServer(devServer)
  }
}

main().catch(error => {
  console.error(error.stack || error)
  process.exitCode = 1
})
