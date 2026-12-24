import { version } from '../package.json'
import { t } from './i18n'
import { log } from './logger'

const project = 'https://github.com/that-sky-project/ThatSkyModelViewerWinuiAndWebui'

type AboutOptions = {
  captureDiagnostics: () => string
  writeClipboard: (value: string) => Promise<void>
}

export function initAbout(options: AboutOptions) {
  const button = document.querySelector<HTMLButtonElement>('#about')!
  const popup = document.querySelector<HTMLElement>('#about-popover')!
  const closeButton = popup.querySelector<HTMLButtonElement>('#about-close')!
  const diagnosticsButton = popup.querySelector<HTMLButtonElement>('#about-copy-diagnostics')!
  const diagnosticsFeedback = popup.querySelector<HTMLElement>('#about-diagnostics-feedback')!
  const feedbackShell = popup.querySelector<HTMLElement>('.about-feedback-shell')!
  let feedbackKey: 'shared.diagnosticsCopied' | 'shared.diagnosticsCopyFailed' | undefined
  function position() {
    const anchor = button.getBoundingClientRect()
    popup.style.top = `${anchor.bottom + 6}px`
    popup.style.left = `${Math.max(8, Math.min(anchor.left, window.innerWidth - popup.offsetWidth - 8))}px`
  }
  function renderFeedback() {
    diagnosticsFeedback.textContent = feedbackKey ? t(feedbackKey) : ''
    diagnosticsFeedback.dataset.state = feedbackKey === 'shared.diagnosticsCopyFailed' ? 'error' : 'ok'
    feedbackShell.dataset.open = String(Boolean(feedbackKey))
  }
  const notice = popup.querySelector<HTMLAnchorElement>('#about-notice')!
  function refresh() {
    if (popup.hidden) return
    notice.href = project + (document.documentElement.lang === 'en-US'
      ? '/blob/main/README.en-us.md#legal-notice'
      : '/blob/main/README.md#legal-notice')
    renderFeedback()
    position()
  }
  function close(restoreFocus = false) {
    if (popup.hidden) return
    popup.hidden = true
    button.setAttribute('aria-expanded', 'false')
    if (restoreFocus) button.focus()
  }
  popup.querySelector('#about-version')!.textContent = `Sky Model Viewer · v${version}`
  popup.querySelector<HTMLAnchorElement>('#about-project')!.href = project
  button.addEventListener('click', () => {
    if (!popup.hidden) { close(); return }
    feedbackKey = undefined
    renderFeedback()
    popup.hidden = false
    button.setAttribute('aria-expanded', 'true')
    button.setAttribute('aria-label', t('shared.about'))
    refresh()
    popup.focus()
  })
  closeButton.addEventListener('click', () => close(true))
  diagnosticsButton.addEventListener('click', async () => {
    try {
      await options.writeClipboard(options.captureDiagnostics())
      feedbackKey = 'shared.diagnosticsCopied'
      renderFeedback()
      log.info('about', 'diagnostics_copied', 'Diagnostics copied')
    } catch (error) {
      feedbackKey = 'shared.diagnosticsCopyFailed'
      renderFeedback()
      log.error('about', 'diagnostics_copy_failed', 'Diagnostics copy failed', undefined, error)
    }
  })
  document.addEventListener('pointerdown', event => {
    if (event.target instanceof Node && !popup.contains(event.target) && !button.contains(event.target)) close()
  })
  document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && !popup.hidden) { event.stopPropagation(); close(true) }
  })
  window.addEventListener('resize', refresh)
  return refresh
}
