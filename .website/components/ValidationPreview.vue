<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { loadAcanthisWasm } from './acanthisWasm'

const email = ref('ada@example.com')
const locale = ref('en')
const state = ref('valid')
const runtimeMode = ref('loading') // 'loading' | 'wasm' | 'fallback'
const issueCode = ref('email')
const issuePointer = ref('/account/email')
const issueMessage = ref('')
const parsedEmail = ref('ada@example.com')
const revision = ref(1)

let wasmApi = null
let timer

const message = computed(() => {
  if (state.value === 'pending') {
    return locale.value === 'it' ? 'Controllo in corso…' : 'Checking your edit…'
  }
  if (state.value === 'valid') {
    return locale.value === 'it' ? 'Indirizzo email valido.' : 'Email looks good.'
  }
  return (
    issueMessage.value ||
    (locale.value === 'it'
      ? 'Il valore deve essere un indirizzo email valido'
      : 'Value must be a valid email address')
  )
})

function runCheckNow(value) {
  if (wasmApi) {
    const res = wasmApi.validateEmail(value, locale.value)
    revision.value = res.revision
    issuePointer.value = res.pointer || '/account/email'
    if (res.isValid) {
      state.value = 'valid'
      parsedEmail.value = res.value ?? value.trim()
      issueMessage.value = ''
      issueCode.value = ''
    } else {
      state.value = 'invalid'
      parsedEmail.value = ''
      issueCode.value = res.code || 'email'
      issueMessage.value = res.message || ''
    }
    return
  }

  const trimmed = value.trim()
  const ok = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed)
  state.value = ok ? 'valid' : 'invalid'
  parsedEmail.value = ok ? trimmed : ''
  issuePointer.value = '/account/email'
  issueCode.value = ok ? '' : 'email'
  issueMessage.value = ok
    ? ''
    : locale.value === 'it'
      ? 'Il valore deve essere un indirizzo email valido'
      : 'Value must be a valid email address'
}

function check(value) {
  email.value = value
  clearTimeout(timer)
  state.value = 'pending'
  timer = setTimeout(() => runCheckNow(value), 220)
}

function setLocale(next) {
  locale.value = next
  clearTimeout(timer)
  runCheckNow(email.value)
}

onMounted(async () => {
  try {
    wasmApi = await loadAcanthisWasm()
    runtimeMode.value = 'wasm'
    runCheckNow(email.value)
  } catch {
    runtimeMode.value = 'fallback'
  }
})

onBeforeUnmount(() => clearTimeout(timer))
</script>

<template>
  <section class="live-showcase" aria-labelledby="live-title">
    <div class="live-copy">
      <p class="eyebrow">LIVE VALIDATION</p>
      <h2 id="live-title">An edit.<br>A check.<br><em>A clear answer.</em></h2>
      <p>Keep validation close to the field. Live sessions track edits, async checks, and localized errors as your data changes.</p>
      <div class="live-links">
        <a href="/live-validation.html">Explore live validation <span aria-hidden="true">↗</span></a>
        <a class="secondary-link" href="/playground.html">Open full Wasm playground <span aria-hidden="true">→</span></a>
      </div>
    </div>
    <div class="live-panel" :data-state="state">
      <div class="panel-heading">
        <span class="panel-dot" aria-hidden="true"></span>
        <span>A little room to experiment</span>
        <div class="locale-toggle" role="group" aria-label="Message language">
          <button type="button" :class="{ active: locale === 'en' }" @click="setLocale('en')">EN</button>
          <button type="button" :class="{ active: locale === 'it' }" @click="setLocale('it')">IT</button>
        </div>
        <span class="preview-tag">{{ runtimeMode === 'wasm' ? 'DART WASM' : 'PREVIEW' }}</span>
      </div>
      <div class="field-area">
        <label for="preview-email">Email address</label>
        <div class="input-wrap">
          <input id="preview-email" type="email" :value="email" spellcheck="false" autocomplete="off"
            :aria-invalid="state === 'invalid'" aria-describedby="preview-message"
            @input="check($event.target.value)" />
          <span class="field-symbol" aria-hidden="true">{{ state === 'pending' ? '…' : state === 'valid' ? '✓' : '!' }}</span>
        </div>
        <p id="preview-message" class="field-message" role="status" aria-live="polite">{{ message }}</p>
        <div class="examples">
          <span>Try an example</span>
          <button type="button" @click="check('ada@')">Incomplete email</button>
          <button type="button" @click="check(' ada@example.com ')">With spaces (.trim)</button>
          <button type="button" @click="check('ada@example.com')">Valid email</button>
        </div>
      </div>
      <div class="result-area" :aria-busy="state === 'pending'">
        <div class="result-heading">
          <span>FIELD RESULT {{ runtimeMode === 'wasm' ? `· REV ${revision}` : '' }}</span>
          <span class="state-label">{{ state === 'pending' ? 'Checking' : state === 'valid' ? 'Valid' : 'Needs attention' }}</span>
        </div>
        <div class="result-line">
          <span class="result-path">
            <code>{{ issuePointer }}</code>
            <span v-if="state === 'invalid' && issueCode" class="issue-code">code: {{ issueCode }}</span>
            <span v-else-if="state === 'valid' && parsedEmail && parsedEmail !== email" class="trimmed-pill">trimmed → {{ parsedEmail }}</span>
          </span>
          <span class="result-connector" aria-hidden="true"></span>
          <span class="result-icon" aria-hidden="true">{{ state === 'pending' ? '· · ·' : state === 'valid' ? '✓' : '!' }}</span>
        </div>
        <p>{{ state === 'pending' ? 'Running schema check…' : state === 'valid' ? 'Parsed and validated by Acanthis.' : 'A precise path, a stable code, and a message you can localize.' }}</p>
      </div>
      <p class="preview-note">
        {{ runtimeMode === 'wasm'
          ? 'Powered by real Acanthis running live on Dart WebAssembly (watch + i18n).'
          : 'Interactive preview (enable WebAssembly GC for live Dart runtime).' }}
      </p>
    </div>
  </section>
</template>

<style scoped>
.live-showcase { display: grid; grid-template-columns: .85fr 1.15fr; gap: 80px; align-items: center; padding: 72px 0 80px; border-top: 1px solid var(--vp-c-divider); }
.eyebrow { color: var(--vp-c-brand-1); font-size: 11px; font-weight: 700; letter-spacing: .13em; }
h2 { margin: 20px 0; font: 400 clamp(36px, 4vw, 52px)/1.12 Georgia, serif; letter-spacing: -.035em; }
h2 em { color: var(--vp-c-brand-1); }
.live-copy > p:not(.eyebrow) { max-width: 370px; color: var(--vp-c-text-2); font-size: 16px; line-height: 1.8; }
.live-links { display: flex; flex-wrap: wrap; gap: 14px 24px; margin-top: 24px; font-size: 14px; font-weight: 600; }
.live-links a { color: var(--vp-c-brand-1); }
.live-links a.secondary-link { color: var(--vp-c-text-2); font-weight: 500; }
.live-links a.secondary-link:hover { color: var(--vp-c-brand-1); }
.live-panel { min-width: 0; border: 1px solid var(--vp-c-divider); border-radius: 16px; background: var(--vp-c-bg-elv); box-shadow: 0 20px 60px #302b2908; --result-color: #34745b; }
.live-panel[data-state='invalid'] { --result-color: var(--vp-c-brand-1); }
.live-panel[data-state='pending'] { --result-color: var(--vp-c-text-2); }
:global(.dark) .live-panel[data-state='valid'] { --result-color: #92cdb1; }
.panel-heading { display: flex; align-items: center; gap: 8px; padding: 16px 22px; border-bottom: 1px solid var(--vp-c-divider); font-size: 12px; }
.panel-dot { width: 6px; height: 6px; border-radius: 50%; background: var(--vp-c-brand-1); }
.locale-toggle { display: inline-flex; margin-left: auto; border: 1px solid var(--vp-c-divider); border-radius: 5px; overflow: hidden; }
.locale-toggle button { padding: 3px 8px; border: none; border-radius: 0; background: transparent; color: var(--vp-c-text-3); font-size: 10px; font-weight: 600; cursor: pointer; }
.locale-toggle button.active { background: var(--vp-c-brand-soft); color: var(--vp-c-brand-1); }
.preview-tag { color: var(--vp-c-text-3); font-size: 9px; letter-spacing: .08em; }
.field-area { padding: 28px; }
label { display: block; margin-bottom: 9px; font-size: 13px; font-weight: 600; }
.input-wrap { position: relative; }
input { width: 100%; min-width: 0; padding: 13px 42px 13px 14px; border: 1px solid var(--result-color); border-radius: 6px; background: var(--vp-c-bg); color: var(--vp-c-text-1); font: inherit; font-size: 16px; }
.field-symbol { position: absolute; right: 15px; top: 12px; color: var(--result-color); font-weight: 700; }
.field-message { margin-top: 8px; font-size: 12px; color: var(--result-color); }
.examples { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-top: 24px; font-size: 11px; }
.examples > span { color: var(--vp-c-text-3); margin-right: 3px; }
.examples button { padding: 7px 10px; border: 1px solid var(--vp-c-divider); border-radius: 5px; cursor: pointer; color: var(--vp-c-text-2); }
.examples button:hover { border-color: var(--vp-c-brand-1); color: var(--vp-c-brand-1); }
.result-area { margin: 0 28px; padding: 20px; background: var(--vp-c-bg-alt); border: 1px solid var(--vp-c-divider); border-radius: 8px; }
.result-heading { display: flex; justify-content: space-between; align-items: center; gap: 12px; color: var(--vp-c-text-3); font-size: 10px; letter-spacing: .06em; }
.state-label { color: var(--result-color); letter-spacing: 0; font-size: 11px; }
.result-line { display: flex; gap: 12px; align-items: center; margin: 20px 0 12px; }
.result-path { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; min-width: 0; }
.result-line code { font-size: 13px; overflow-wrap: anywhere; }
.issue-code { padding: 2px 7px; border: 1px solid var(--vp-c-divider); border-radius: 4px; background: var(--vp-c-bg); color: var(--vp-c-brand-1); font-family: var(--vp-font-family-mono); font-size: 11px; line-height: 1.4; white-space: nowrap; }
.trimmed-pill { padding: 2px 7px; border: 1px solid var(--vp-c-divider); border-radius: 4px; background: var(--vp-c-bg); color: var(--result-color); font-family: var(--vp-font-family-mono); font-size: 11px; line-height: 1.4; }
.result-connector { flex: 1; min-width: 16px; height: 1px; background: var(--vp-c-divider); }
.result-icon { color: var(--result-color); font-weight: 700; white-space: nowrap; }
.result-area p { font-size: 12px; color: var(--vp-c-text-2); }
.preview-note { margin: 16px 28px 20px; color: var(--vp-c-text-3); font-size: 11px; }
@media (max-width: 767px) { .live-showcase { grid-template-columns: 1fr; gap: 32px; padding: 48px 0; } .live-copy > p:not(.eyebrow) { max-width: none; } }
@media (max-width: 420px) { .field-area { padding: 20px; } .result-area { margin: 0 20px; padding: 16px; } .panel-heading { padding: 16px; flex-wrap: wrap; } .preview-tag { display: none; } }
</style>
