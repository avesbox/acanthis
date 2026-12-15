<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import CodeEditor from './CodeEditor.vue'
import {
  loadAcanthisWasm,
  type AcanthisLocale,
  type AcanthisWasmApi,
  type FormFieldInfo,
  type PlaygroundIssue,
  type PlaygroundResult,
} from './acanthisWasm'

interface VisualField {
  id: string
  name: string
  type: string
  optional: boolean
  nullable: boolean
  coerce: boolean
  trim: boolean
  min: string
  max: string
  warnMin: string
  enumValues: string
  httpsOnly: boolean
  isoOffset: boolean
}

interface TemplatePreset {
  id: string
  label: string
  code: string
  validInput: Record<string, unknown>
  brokenInput: Record<string, unknown>
  visualSpec?: {
    unknownKeys: 'strip' | 'preserve' | 'reject'
    namingConvention: 'none' | 'snakeCase' | 'kebabCase' | 'pascalCase'
    siblingKind: 'none' | 'atLeastOneOf' | 'exactlyOneOf' | 'mutuallyExclusive' | 'requiredTogether'
    fields: Omit<VisualField, 'id'>[]
  }
}

let fieldCounter = 1
function nextFieldId() {
  return `vf_${fieldCounter++}`
}

const TEMPLATES: TemplatePreset[] = [
  {
    id: 'signup',
    label: 'Signup',
    code: `final signupSchema = object({
  'name': string().trim().min(2).max(40),
  'email': string().trim().email(),
  'password': string()
      .min(6)
      .warn(
        onCheck: (v) => v.length >= 12,
        name: 'app.weak_password',
      ),
  'age': integer().coerce().gte(18).lte(120),
  'role': string().contained(['member', 'editor', 'admin']),
}).optionals(['age']);`,
    validInput: {
      name: '  Ada Lovelace ',
      email: 'ada@example.com',
      password: 'secret12',
      age: '28',
      role: 'admin',
    },
    brokenInput: {
      name: ' A ',
      email: 'not-an-email',
      password: '123',
      age: '15',
      role: 'superuser',
    },
    visualSpec: {
      unknownKeys: 'strip',
      namingConvention: 'none',
      siblingKind: 'none',
      fields: [
        { name: 'name', type: 'string', optional: false, nullable: false, coerce: false, trim: true, min: '2', max: '40', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'email', type: 'email', optional: false, nullable: false, coerce: false, trim: true, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'password', type: 'string', optional: false, nullable: false, coerce: false, trim: false, min: '6', max: '', warnMin: '12', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'age', type: 'integer', optional: true, nullable: false, coerce: true, trim: false, min: '18', max: '120', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'role', type: 'enum', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: 'member, editor, admin', httpsOnly: false, isoOffset: false },
      ],
    },
  },
  {
    id: 'env',
    label: 'Env config',
    code: `final envSchema = object({
  'PORT': integer().coerce().between(1024, 65535),
  'DATABASE_URL': uri().https(),
  'DEBUG': stringBool(),
  'TIMEOUT': duration().coerce().positive(),
  'APP_ENV': string().contained(['development', 'staging', 'production']),
}).unknownKeys(AcanthisUnknownKeys.reject);`,
    validInput: {
      PORT: '8080',
      DATABASE_URL: 'https://db.acanthis.dev/prod',
      DEBUG: 'yes',
      TIMEOUT: 'PT30S',
      APP_ENV: 'production',
    },
    brokenInput: {
      PORT: '80',
      DATABASE_URL: 'http://insecure.local/db',
      DEBUG: 'maybe',
      TIMEOUT: 'PT0S',
      APP_ENV: 'prod',
      EXTRA_KEY: 'unexpected',
    },
    visualSpec: {
      unknownKeys: 'reject',
      namingConvention: 'none',
      siblingKind: 'none',
      fields: [
        { name: 'PORT', type: 'integer', optional: false, nullable: false, coerce: true, trim: false, min: '1024', max: '65535', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'DATABASE_URL', type: 'uri', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: true, isoOffset: false },
        { name: 'DEBUG', type: 'stringBool', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'TIMEOUT', type: 'duration', optional: false, nullable: false, coerce: true, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'APP_ENV', type: 'enum', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: 'development, staging, production', httpsOnly: false, isoOffset: false },
      ],
    },
  },
  {
    id: 'payments',
    label: 'Discriminated union',
    code: `// O(1) tag-indexed dispatch — try switching "method" in the Form!
final paymentSchema = discriminatedUnion('method', {
  'card': object({
    'method': literal('card'),
    'cardNumber': string().card(),
    'currency': string().contained(['USD', 'EUR', 'GBP']),
  }),
  'iban': object({
    'method': literal('iban'),
    'iban': string().iban(),
    'currency': string().contained(['EUR', 'GBP']),
  }),
});`,
    validInput: {
      method: 'iban',
      iban: 'DE89370400440532013000',
      currency: 'EUR',
    },
    brokenInput: {
      method: 'card',
      cardNumber: '4242 4242 4242 4243',
      currency: 'BTC',
    },
  },
  {
    id: 'formats',
    label: 'Strict formats',
    code: `final eventSchema = object({
  'id': string().uuid(version: UuidVersion.v4),
  'date': string().isoDate(),
  'startsAt': string().isoDateTime(offset: true),
  'checkIn': string().isoTime(),
  'webhook': string().url(
    protocol: RegExp(r'^https$'),
    hostname: RegExp(r'^(?:[a-z0-9-]+\\.)?acanthis\\.dev$'),
  ),
});`,
    validInput: {
      id: '550e8400-e29b-41d4-a716-446655440000',
      date: '2026-06-15',
      startsAt: '2026-06-15T14:30:00+02:00',
      checkIn: '14:00:00',
      webhook: 'https://hooks.acanthis.dev/events',
    },
    brokenInput: {
      id: 'not-a-uuid',
      date: '2026-02-30',
      startsAt: '2026-06-15 14:30:00',
      checkIn: '25:99:00',
      webhook: 'http://evil.example/hook',
    },
    visualSpec: {
      unknownKeys: 'strip',
      namingConvention: 'none',
      siblingKind: 'none',
      fields: [
        { name: 'id', type: 'uuid', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'date', type: 'isoDate', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'startsAt', type: 'isoDateTime', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: true },
        { name: 'checkIn', type: 'isoTime', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
        { name: 'webhook', type: 'url', optional: false, nullable: false, coerce: false, trim: false, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: true, isoOffset: false },
      ],
    },
  },
  {
    id: 'nested',
    label: 'Nested & rules',
    code: `// Accepts snake_case wire keys and enforces atLeastOneOf on contact
final bookingSchema = object({
  'bookingId': string().uuid(version: UuidVersion.v4),
  'tags': set(string().min(2)).min(1),
  'contact': object({
    'email': string().trim().email(),
    'phone': string().min(7),
  })
      .optionals(['email', 'phone'])
      .atLeastOneOf(['email', 'phone']),
}).namingConvention(AcanthisNamingConvention.snakeCase);`,
    validInput: {
      booking_id: '550e8400-e29b-41d4-a716-446655440000',
      tags: ['dart', 'wasm'],
      contact: {
        email: 'grace@example.com',
      },
    },
    brokenInput: {
      booking_id: 'bad-id',
      tags: ['x', 'x'],
      contact: {},
    },
  },
]

const VISUAL_TYPES = [
  { value: 'string', label: 'string()' },
  { value: 'email', label: 'email()' },
  { value: 'url', label: 'url()' },
  { value: 'uuid', label: 'uuid(v4)' },
  { value: 'isoDate', label: 'isoDate()' },
  { value: 'isoDateTime', label: 'isoDateTime()' },
  { value: 'isoTime', label: 'isoTime()' },
  { value: 'iban', label: 'iban()' },
  { value: 'card', label: 'card()' },
  { value: 'integer', label: 'integer()' },
  { value: 'number', label: 'number()' },
  { value: 'boolean', label: 'boolean()' },
  { value: 'stringBool', label: 'stringBool()' },
  { value: 'enum', label: 'contained([...])' },
  { value: 'uri', label: 'uri()' },
  { value: 'duration', label: 'duration()' },
]

// Core workbench state
const activeTemplateId = ref<string>('signup')
const schemaMode = ref<'code' | 'visual'>('code')
const inputMode = ref<'form' | 'json'>('form')
const outputTab = ref<'result' | 'transport' | 'schema'>('result')
const locale = ref<AcanthisLocale>('en')
const showApiRef = ref<boolean>(false)
const dartEditorRef = ref<InstanceType<typeof CodeEditor> | null>(null)

const API_GROUPS = [
  {
    title: 'Fields (insert into object)',
    mode: 'field' as const,
    items: [
      { label: 'email', code: "'email': string().trim().email()," },
      { label: 'url (https)', code: "'website': string().url(protocol: RegExp(r'^https$'))," },
      { label: 'uuid v4', code: "'id': string().uuid(version: UuidVersion.v4)," },
      { label: 'isoDate', code: "'date': string().isoDate()," },
      { label: 'isoDateTime', code: "'timestamp': string().isoDateTime(offset: true)," },
      { label: 'isoTime', code: "'time': string().isoTime()," },
      { label: 'iban', code: "'iban': string().iban()," },
      { label: 'card', code: "'card': string().card()," },
      { label: 'int (coerce)', code: "'count': integer().coerce().gte(0)," },
      { label: 'enum / contained', code: "'status': string().contained(['draft', 'published'])," },
      { label: 'stringBool', code: "'enabled': stringBool()," },
      { label: 'duration', code: "'timeout': duration().coerce().positive()," },
      { label: 'uri (https)', code: "'endpoint': uri().https()," },
      { label: 'set', code: "'tags': set(string().min(2)).min(1)," },
    ],
  },
  {
    title: 'Modifiers (insert at cursor)',
    mode: 'cursor' as const,
    items: [
      { label: '.trim()', code: '.trim()' },
      { label: '.coerce()', code: '.coerce()' },
      { label: '.nullable()', code: '.nullable()' },
      { label: '.min(n)', code: '.min($0)' },
      { label: '.max(n)', code: '.max($0)' },
      { label: '.between(a, b)', code: '.between($0, 100)' },
      { label: '.pattern(...)', code: ".pattern(RegExp(r'^$0$'))" },
      { label: '.warn(...)', code: "\n      .warn(onCheck: (v) => v.length >= $0, name: 'app.weak_password')" },
    ],
  },
  {
    title: 'Object rules (insert at cursor)',
    mode: 'cursor' as const,
    items: [
      { label: '.optionals([...])', code: "\n  .optionals(['$0'])" },
      { label: '.unknownKeys(reject)', code: '\n  .unknownKeys(AcanthisUnknownKeys.reject)' },
      { label: '.namingConvention(snakeCase)', code: '\n  .namingConvention(AcanthisNamingConvention.snakeCase)' },
      { label: '.atLeastOneOf([...])', code: "\n  .atLeastOneOf(['$0', ''])" },
      { label: '.exactlyOneOf([...])', code: "\n  .exactlyOneOf(['$0', ''])" },
      { label: '.requiredTogether([...])', code: "\n  .requiredTogether(['$0', ''])" },
    ],
  },
]

function insertApiItem(mode: 'field' | 'cursor', code: string) {
  schemaMode.value = 'code'
  visualSynced.value = false
  if (mode === 'field') {
    dartEditorRef.value?.insertObjectField(code)
  } else {
    dartEditorRef.value?.insertSnippet(code)
  }
}

function quickInsertField() {
  schemaMode.value = 'code'
  visualSynced.value = false
  dartEditorRef.value?.insertObjectField("'$0': string().trim().notEmpty(),")
}

const dartCode = ref<string>(TEMPLATES[0].code)
const inputJson = ref<string>(JSON.stringify(TEMPLATES[0].validInput, null, 2))
const mockSeed = ref<number>(1)

// Visual builder state (progressive disclosure — 1 expanded row at a time)
const visualSynced = ref<boolean>(true)
const visualFields = ref<VisualField[]>([])
const expandedFieldId = ref<string | null>(null)
const visualUnknownKeys = ref<'strip' | 'preserve' | 'reject'>('strip')
const visualNaming = ref<'none' | 'snakeCase' | 'kebabCase' | 'pascalCase'>('none')
const visualSibling = ref<'none' | 'atLeastOneOf' | 'exactlyOneOf' | 'mutuallyExclusive' | 'requiredTogether'>('none')

// Wasm runtime & evaluation state
const wasmApi = ref<AcanthisWasmApi | null>(null)
const wasmStatus = ref<'loading' | 'ready' | 'error'>('loading')
const wasmError = ref<string>('')
const evalResult = ref<PlaygroundResult | null>(null)
const mockNotice = ref<string>('')

// Transient feedback pills
const copiedCode = ref(false)
const copiedOutput = ref(false)
const copiedShare = ref(false)

function loadVisualFromPreset(preset: TemplatePreset) {
  if (!preset.visualSpec) {
    visualSynced.value = false
    visualFields.value = []
    expandedFieldId.value = null
    return
  }
  visualSynced.value = true
  visualUnknownKeys.value = preset.visualSpec.unknownKeys
  visualNaming.value = preset.visualSpec.namingConvention
  visualSibling.value = preset.visualSpec.siblingKind
  visualFields.value = preset.visualSpec.fields.map((f) => ({
    ...f,
    id: nextFieldId(),
  }))
  expandedFieldId.value = null
}

function visualToDart(): string {
  const lines: string[] = ['final schema = object({']
  const optionals: string[] = []
  const fieldNames: string[] = []

  for (const f of visualFields.value) {
    const name = f.name.trim()
    if (!name) continue
    fieldNames.push(name)
    if (f.optional) optionals.push(name)

    let expr = ''
    switch (f.type) {
      case 'integer':
        expr = 'integer()'
        if (f.coerce) expr += '.coerce()'
        if (f.min !== '') expr += `.gte(${Number(f.min)})`
        if (f.max !== '') expr += `.lte(${Number(f.max)})`
        break
      case 'number':
        expr = 'number()'
        if (f.coerce) expr += '.coerce()'
        if (f.min !== '') expr += `.gte(${Number(f.min)})`
        if (f.max !== '') expr += `.lte(${Number(f.max)})`
        break
      case 'boolean':
        expr = 'boolean()'
        if (f.coerce) expr += '.coerce()'
        break
      case 'stringBool':
        expr = 'stringBool()'
        break
      case 'uri':
        expr = 'uri()'
        if (f.httpsOnly) expr += '.https()'
        break
      case 'duration':
        expr = 'duration()'
        if (f.coerce) expr += '.coerce()'
        expr += '.positive()'
        break
      case 'enum': {
        const vals = f.enumValues
          .split(',')
          .map((s) => s.trim())
          .filter(Boolean)
        const list = (vals.length ? vals : ['draft', 'published'])
          .map((v) => `'${v.replace(/'/g, "\\'")}'`)
          .join(', ')
        expr = `string()${f.trim ? '.trim()' : ''}.contained([${list}])`
        break
      }
      default: {
        expr = 'string()'
        if (f.coerce) expr += '.coerce()'
        if (f.trim) expr += '.trim()'
        if (f.type === 'email') expr += '.email()'
        else if (f.type === 'url') {
          expr += f.httpsOnly
            ? `.url(protocol: RegExp(r'^https$'))`
            : `.url(protocol: RegExp(r'^https?$'))`
        } else if (f.type === 'uuid') expr += '.uuid(version: UuidVersion.v4)'
        else if (f.type === 'isoDate') expr += '.isoDate()'
        else if (f.type === 'isoDateTime') {
          expr += f.isoOffset ? '.isoDateTime(offset: true)' : '.isoDateTime()'
        } else if (f.type === 'isoTime') expr += '.isoTime()'
        else if (f.type === 'iban') expr += '.iban()'
        else if (f.type === 'card') expr += '.card()'
        else {
          if (f.min !== '') expr += `.min(${Number(f.min)})`
          if (f.max !== '') expr += `.max(${Number(f.max)})`
        }
        if (f.warnMin !== '' && Number(f.warnMin) > 0) {
          const threshold = Number(f.warnMin)
          const code = name.toLowerCase().includes('pass')
            ? 'app.weak_password'
            : 'app.short_warning'
          expr += `\n      .warn(onCheck: (v) => v.length >= ${threshold}, name: '${code}')`
        }
      }
    }
    if (f.nullable) expr += '.nullable()'
    lines.push(`  '${name.replace(/'/g, "\\'")}': ${expr},`)
  }

  let tail = '})'
  if (optionals.length > 0) {
    tail += `\n  .optionals([${optionals.map((o) => `'${o}'`).join(', ')}])`
  }
  if (visualUnknownKeys.value !== 'strip') {
    tail += `\n  .unknownKeys(AcanthisUnknownKeys.${visualUnknownKeys.value})`
  }
  if (visualNaming.value !== 'none') {
    tail += `\n  .namingConvention(AcanthisNamingConvention.${visualNaming.value})`
  }
  if (visualSibling.value !== 'none' && fieldNames.length >= 2) {
    tail += `\n  .${visualSibling.value}([${fieldNames.slice(0, 2).map((n) => `'${n}'`).join(', ')}])`
  }
  lines.push(`${tail};`)
  return lines.join('\n')
}

function syncVisualToCode() {
  if (!visualSynced.value) return
  dartCode.value = visualToDart()
}

function onDartCodeEdit(next: string) {
  dartCode.value = next
  visualSynced.value = false
}

function startFreshVisual() {
  visualSynced.value = true
  visualUnknownKeys.value = 'strip'
  visualNaming.value = 'none'
  visualSibling.value = 'none'
  visualFields.value = [
    { id: nextFieldId(), name: 'email', type: 'email', optional: false, nullable: false, coerce: false, trim: true, min: '', max: '', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
    { id: nextFieldId(), name: 'age', type: 'integer', optional: true, nullable: false, coerce: true, trim: false, min: '18', max: '120', warnMin: '', enumValues: '', httpsOnly: false, isoOffset: false },
  ]
  expandedFieldId.value = visualFields.value[0].id
  syncVisualToCode()
  inputJson.value = JSON.stringify({ email: 'ada@example.com', age: '28' }, null, 2)
}

function addVisualField() {
  const idx = visualFields.value.length + 1
  const created: VisualField = {
    id: nextFieldId(),
    name: `field${idx}`,
    type: 'string',
    optional: false,
    nullable: false,
    coerce: false,
    trim: false,
    min: '',
    max: '',
    warnMin: '',
    enumValues: '',
    httpsOnly: false,
    isoOffset: false,
  }
  visualFields.value.push(created)
  expandedFieldId.value = created.id
  syncVisualToCode()
}

function removeVisualField(id: string) {
  visualFields.value = visualFields.value.filter((f) => f.id !== id)
  if (expandedFieldId.value === id) expandedFieldId.value = null
  syncVisualToCode()
}

function fieldSummary(f: VisualField): string {
  const parts: string[] = []
  if (f.trim) parts.push('trim')
  if (f.coerce) parts.push('coerce')
  if (f.min !== '') parts.push(`min ${f.min}`)
  if (f.max !== '') parts.push(`max ${f.max}`)
  if (f.warnMin !== '') parts.push(`warn <${f.warnMin}`)
  if (f.httpsOnly) parts.push('https')
  if (f.isoOffset) parts.push('offset')
  if (f.optional) parts.push('optional')
  if (f.nullable) parts.push('nullable')
  return parts.join(' · ')
}

function selectTemplate(preset: TemplatePreset) {
  activeTemplateId.value = preset.id
  dartCode.value = preset.code
  inputJson.value = JSON.stringify(preset.validInput, null, 2)
  loadVisualFromPreset(preset)
  mockNotice.value = ''
}

function resetTemplate() {
  const preset = TEMPLATES.find((t) => t.id === activeTemplateId.value) ?? TEMPLATES[0]
  selectTemplate(preset)
}

// Live evaluation
function runEvaluation() {
  if (!wasmApi.value) return
  evalResult.value = wasmApi.value.evalDsl(dartCode.value, inputJson.value, locale.value)
}

watch([dartCode, inputJson, locale], () => {
  mockNotice.value = ''
  runEvaluation()
})

// Parsed input object for Form mode
const parsedInputObject = computed<Record<string, unknown> | null>(() => {
  try {
    const parsed = JSON.parse(inputJson.value)
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed as Record<string, unknown>
    }
    return null
  } catch {
    return null
  }
})

const formFields = computed<FormFieldInfo[]>(() => evalResult.value?.formFields ?? [])

const issuesByField = computed<Record<string, PlaygroundIssue[]>>(() => {
  const map: Record<string, PlaygroundIssue[]> = {}
  for (const issue of evalResult.value?.issues ?? []) {
    const key = issue.field || '/'
    if (!map[key]) map[key] = []
    map[key].push(issue)
  }
  return map
})

function readFormValue(field: FormFieldInfo): unknown {
  const obj = parsedInputObject.value
  if (!obj) return undefined
  if (field.name in obj) return obj[field.name]
  // Also recognize snake_case alias if present in JSON
  const snake = field.name.replace(/([A-Z])/g, '_$1').toLowerCase()
  if (snake in obj) return obj[snake]
  return undefined
}

function activeInputKey(field: FormFieldInfo): string {
  const obj = parsedInputObject.value
  if (obj) {
    if (field.name in obj) return field.name
    const snake = field.name.replace(/([A-Z])/g, '_$1').toLowerCase()
    if (snake in obj) return snake
  }
  return field.name
}

function updateFormField(field: FormFieldInfo, rawValue: unknown) {
  const current = parsedInputObject.value ? { ...parsedInputObject.value } : {}
  const key = activeInputKey(field)

  if (rawValue === undefined) {
    delete current[key]
  } else {
    current[key] = rawValue
  }

  // If user switches a discriminatedUnion tag, seed a helpful starter for the branch
  if (field.isDiscriminator && typeof rawValue === 'string') {
    if (rawValue === 'card' && !('cardNumber' in current)) {
      delete current.iban
      current.cardNumber = '4242 4242 4242 4242'
      current.currency = current.currency || 'USD'
    } else if (rawValue === 'iban' && !('iban' in current)) {
      delete current.cardNumber
      current.iban = 'DE89370400440532013000'
      current.currency = 'EUR'
    }
  }

  inputJson.value = JSON.stringify(current, null, 2)
}

function onNumberInput(field: FormFieldInfo, str: string) {
  if (str === '') {
    updateFormField(field, '')
    return
  }
  const num = Number(str)
  updateFormField(field, Number.isNaN(num) ? str : num)
}

function onJsonFieldInput(field: FormFieldInfo, str: string) {
  try {
    updateFormField(field, JSON.parse(str))
  } catch {
    updateFormField(field, str)
  }
}

function formatJsonFieldValue(val: unknown): string {
  if (val === undefined) return ''
  if (typeof val === 'string') return val
  try {
    return JSON.stringify(val)
  } catch {
    return String(val)
  }
}

function fillMock() {
  if (!wasmApi.value) return
  mockSeed.value += 1
  const res = wasmApi.value.mockDsl(dartCode.value, mockSeed.value)
  if (res.ok && res.json) {
    inputJson.value = res.json
    mockNotice.value = ''
  } else {
    mockNotice.value = res.error
      ? `Mock skipped: ${res.error.replace(/^AcanthisMockException:\s*/, '')}`
      : 'Could not auto-mock this custom schema'
  }
}

function breakInput() {
  const preset = TEMPLATES.find((t) => t.id === activeTemplateId.value)
  if (preset && dartCode.value.trim() === preset.code.trim()) {
    inputJson.value = JSON.stringify(preset.brokenInput, null, 2)
    return
  }
  const obj = parsedInputObject.value
  if (obj) {
    const broken: Record<string, unknown> = {}
    for (const [k, v] of Object.entries(obj)) {
      if (typeof v === 'string') broken[k] = ''
      else if (typeof v === 'number') broken[k] = -999
      else if (typeof v === 'boolean') broken[k] = 'not-bool'
      else broken[k] = null
    }
    inputJson.value = JSON.stringify(broken, null, 2)
  }
}

function injectExtraKey() {
  const current = parsedInputObject.value ? { ...parsedInputObject.value } : {}
  if ('_extra' in current) {
    delete current._extra
  } else {
    current._extra = 'unexpected'
  }
  inputJson.value = JSON.stringify(current, null, 2)
}

const hasExtraKey = computed(() => {
  const obj = parsedInputObject.value
  return Boolean(obj && '_extra' in obj)
})

// Output formatting
const statusSummary = computed(() => {
  const r = evalResult.value
  if (!r) return { tone: 'muted', text: 'Loading Wasm...' }
  if (r.schemaError) return { tone: 'error', text: 'Schema error' }
  if (r.parseError) return { tone: 'error', text: 'Invalid JSON' }
  if (r.isValid) {
    const warnCount = (r.issues ?? []).filter((i) => i.severity === 'warning').length
    if (warnCount > 0) {
      return {
        tone: 'warn',
        text: `Valid · ${warnCount} warning${warnCount === 1 ? '' : 's'}`,
      }
    }
    return { tone: 'ok', text: 'Valid' }
  }
  const errCount = (r.issues ?? []).filter((i) => i.severity === 'error').length
  return {
    tone: 'error',
    text: `${errCount} error${errCount === 1 ? '' : 's'}`,
  }
})

const formattedParsedValue = computed(() => {
  if (!evalResult.value?.ok || !evalResult.value.isValid) return ''
  return JSON.stringify(evalResult.value.value, null, 2)
})

const formattedTransport = computed(() => {
  if (!evalResult.value?.transport) return ''
  return JSON.stringify(evalResult.value.transport, null, 2)
})

const activeOutputCopyText = computed(() => {
  if (outputTab.value === 'transport') return formattedTransport.value
  if (outputTab.value === 'schema') return evalResult.value?.jsonSchema ?? ''
  return formattedParsedValue.value || JSON.stringify(evalResult.value?.issues ?? [], null, 2)
})

async function copyText(text: string, flag: typeof copiedCode) {
  if (!text || typeof navigator === 'undefined') return
  try {
    await navigator.clipboard.writeText(text)
    flag.value = true
    setTimeout(() => {
      flag.value = false
    }, 1500)
  } catch {
    // Ignore clipboard failure
  }
}

// URL hash sharing (#s=base64)
function encodeShareState(payload: { code: string; input: string; locale: AcanthisLocale }): string {
  const bytes = new TextEncoder().encode(JSON.stringify(payload))
  let bin = ''
  for (const b of bytes) bin += String.fromCharCode(b)
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
}

function decodeShareState(hash: string): { code: string; input: string; locale?: AcanthisLocale } | null {
  const match = hash.match(/#s=([A-Za-z0-9_-]+)/)
  if (!match) return null
  try {
    const b64 = match[1].replace(/-/g, '+').replace(/_/g, '/')
    const pad = b64.length % 4 === 0 ? '' : '='.repeat(4 - (b64.length % 4))
    const bin = atob(b64 + pad)
    const bytes = Uint8Array.from(bin, (c) => c.charCodeAt(0))
    const parsed = JSON.parse(new TextDecoder().decode(bytes))
    if (typeof parsed?.code === 'string' && typeof parsed?.input === 'string') {
      return parsed
    }
    return null
  } catch {
    return null
  }
}

async function sharePlayground() {
  if (typeof window === 'undefined') return
  const encoded = encodeShareState({
    code: dartCode.value,
    input: inputJson.value,
    locale: locale.value,
  })
  const url = `${window.location.origin}${window.location.pathname}#s=${encoded}`
  window.history.replaceState(null, '', `#s=${encoded}`)
  await copyText(url, copiedShare)
}

onMounted(async () => {
  loadVisualFromPreset(TEMPLATES[0])

  if (typeof window !== 'undefined' && window.location.hash) {
    const shared = decodeShareState(window.location.hash)
    if (shared) {
      dartCode.value = shared.code
      inputJson.value = shared.input
      if (shared.locale === 'it' || shared.locale === 'en') {
        locale.value = shared.locale
      }
      activeTemplateId.value = ''
      visualSynced.value = false
    }
  }

  try {
    wasmApi.value = await loadAcanthisWasm()
    wasmStatus.value = 'ready'
    runEvaluation()
  } catch (err) {
    wasmStatus.value = 'error'
    wasmError.value = err instanceof Error ? err.message : String(err)
  }
})
</script>

<template>
  <div class="pg-shell">
    <!-- Top toolbar -->
    <header class="pg-toolbar">
      <div class="pg-toolbar-left">
        <span class="pg-brand">Playground</span>
        <div class="pg-presets" role="tablist" aria-label="Schema examples">
          <button
            v-for="preset in TEMPLATES"
            :key="preset.id"
            type="button"
            class="pg-preset"
            :class="{ 'is-active': activeTemplateId === preset.id }"
            @click="selectTemplate(preset)"
          >
            {{ preset.label }}
          </button>
        </div>
      </div>

      <div class="pg-toolbar-right">
        <span class="pg-runtime" :class="`is-${wasmStatus}`">
          <span class="pg-dot" />
          <template v-if="wasmStatus === 'ready'">
            Dart Wasm
            <span v-if="evalResult?.elapsedUs !== undefined" class="pg-timing">
              {{ evalResult.elapsedUs }} µs
            </span>
          </template>
          <template v-else-if="wasmStatus === 'loading'">Loading Wasm...</template>
          <template v-else>Wasm unavailable</template>
        </span>

        <div class="pg-seg" role="group" aria-label="Error message locale">
          <button
            type="button"
            class="pg-seg-btn"
            :class="{ 'is-active': locale === 'en' }"
            @click="locale = 'en'"
          >
            EN
          </button>
          <button
            type="button"
            class="pg-seg-btn"
            :class="{ 'is-active': locale === 'it' }"
            @click="locale = 'it'"
          >
            IT
          </button>
        </div>

        <button type="button" class="pg-btn pg-btn-share" @click="sharePlayground">
          {{ copiedShare ? 'Link copied' : 'Share' }}
        </button>
      </div>
    </header>

    <div v-if="wasmStatus === 'error'" class="pg-fatal">
      Failed to initialize Acanthis Wasm: {{ wasmError }}
    </div>

    <!-- Main 2-column IDE workbench -->
    <main class="pg-workbench">
      <!-- LEFT PANE: Schema (Dart code or Visual builder) -->
      <section class="pg-pane pg-pane-schema">
        <div class="pg-pane-head">
          <div class="pg-seg" role="tablist" aria-label="Schema editor mode">
            <button
              type="button"
              class="pg-seg-btn"
              :class="{ 'is-active': schemaMode === 'code' }"
              @click="schemaMode = 'code'"
            >
              Dart code
            </button>
            <button
              type="button"
              class="pg-seg-btn"
              :class="{ 'is-active': schemaMode === 'visual' }"
              @click="schemaMode = 'visual'"
            >
              Visual
            </button>
          </div>

          <div class="pg-pane-actions">
            <button
              v-show="schemaMode === 'code'"
              type="button"
              class="pg-ghost-btn"
              title="Insert a new field inside object({...})"
              @click="quickInsertField"
            >
              + Field
            </button>
            <button
              v-show="schemaMode === 'code'"
              type="button"
              class="pg-ghost-btn"
              :class="{ 'is-lit': showApiRef }"
              title="Browse and click to insert Acanthis schemas and rules"
              @click="showApiRef = !showApiRef"
            >
              API
            </button>
            <button type="button" class="pg-ghost-btn" @click="resetTemplate">
              Reset
            </button>
            <button
              type="button"
              class="pg-ghost-btn"
              @click="copyText(dartCode, copiedCode)"
            >
              {{ copiedCode ? 'Copied' : 'Copy' }}
            </button>
          </div>
        </div>

        <!-- Dart Code Editor -->
        <div v-show="schemaMode === 'code'" class="pg-pane-body pg-editor-wrap">
          <div v-show="showApiRef" class="pg-api-drawer">
            <div v-for="group in API_GROUPS" :key="group.title" class="pg-api-group">
              <div class="pg-api-title">{{ group.title }}</div>
              <div class="pg-api-chips">
                <button
                  v-for="item in group.items"
                  :key="item.label"
                  type="button"
                  class="pg-api-chip"
                  @click="insertApiItem(group.mode, item.code)"
                >
                  {{ item.label }}
                </button>
              </div>
            </div>
          </div>

          <CodeEditor
            ref="dartEditorRef"
            :model-value="dartCode"
            lang="dart"
            aria-label="Acanthis Dart schema editor"
            :error-line="evalResult?.schemaError ? evalResult.line ?? null : null"
            @update:model-value="onDartCodeEdit"
          />

          <div v-if="evalResult?.schemaError" class="pg-diag-bar is-error">
            <span class="pg-diag-loc">
              Ln {{ evalResult.line ?? 1 }}, Col {{ evalResult.column ?? 1 }}
            </span>
            <span class="pg-diag-msg">{{ evalResult.schemaError }}</span>
          </div>
          <div v-else class="pg-editor-hint">
            <span>Type <code>.</code> or press <kbd>Ctrl</kbd>+<kbd>Space</kbd> for autocomplete</span>
            <button type="button" class="pg-link-btn" @click="showApiRef = !showApiRef">
              {{ showApiRef ? 'Hide API reference' : 'Browse API' }}
            </button>
          </div>
        </div>

        <!-- Visual Progressive-Disclosure Builder -->
        <div v-show="schemaMode === 'visual'" class="pg-pane-body pg-visual-body">
          <div v-if="!visualSynced" class="pg-visual-notice">
            <p>
              You are editing custom Dart code (such as unions, nested objects, or
              custom checks). Keep editing in <strong>Dart code</strong>, or start a
              visual object schema below.
            </p>
            <div class="pg-visual-notice-actions">
              <button type="button" class="pg-btn" @click="schemaMode = 'code'">
                Back to Dart code
              </button>
              <button type="button" class="pg-ghost-btn" @click="startFreshVisual">
                Start visual object
              </button>
            </div>
          </div>

          <div v-else class="pg-visual-inner">
            <div class="pg-visual-list">
              <div
                v-for="field in visualFields"
                :key="field.id"
                class="pg-vrow"
                :class="{ 'is-open': expandedFieldId === field.id }"
              >
                <div
                  class="pg-vrow-head"
                  @click="expandedFieldId = expandedFieldId === field.id ? null : field.id"
                >
                  <span class="pg-vrow-caret">{{ expandedFieldId === field.id ? '▾' : '▸' }}</span>
                  <span class="pg-vrow-name">{{ field.name || '(unnamed)' }}</span>
                  <span class="pg-vrow-type">{{ field.type }}</span>
                  <span class="pg-vrow-meta">{{ fieldSummary(field) }}</span>
                  <button
                    type="button"
                    class="pg-vrow-del"
                    title="Remove field"
                    @click.stop="removeVisualField(field.id)"
                  >
                    ×
                  </button>
                </div>

                <div v-show="expandedFieldId === field.id" class="pg-vrow-edit">
                  <div class="pg-vgrid">
                    <label class="pg-vfield">
                      <span>Name</span>
                      <input
                        v-model="field.name"
                        type="text"
                        class="pg-input"
                        @input="syncVisualToCode"
                      />
                    </label>
                    <label class="pg-vfield">
                      <span>Schema</span>
                      <select
                        v-model="field.type"
                        class="pg-select"
                        @change="syncVisualToCode"
                      >
                        <option
                          v-for="t in VISUAL_TYPES"
                          :key="t.value"
                          :value="t.value"
                        >
                          {{ t.label }}
                        </option>
                      </select>
                    </label>
                  </div>

                  <div
                    v-if="field.type === 'string' || field.type === 'integer' || field.type === 'number'"
                    class="pg-vgrid"
                  >
                    <label class="pg-vfield">
                      <span>Min</span>
                      <input
                        v-model="field.min"
                        type="number"
                        class="pg-input"
                        placeholder="none"
                        @input="syncVisualToCode"
                      />
                    </label>
                    <label class="pg-vfield">
                      <span>Max</span>
                      <input
                        v-model="field.max"
                        type="number"
                        class="pg-input"
                        placeholder="none"
                        @input="syncVisualToCode"
                      />
                    </label>
                    <label v-if="field.type === 'string'" class="pg-vfield">
                      <span>Warn below</span>
                      <input
                        v-model="field.warnMin"
                        type="number"
                        class="pg-input"
                        placeholder="e.g. 12"
                        @input="syncVisualToCode"
                      />
                    </label>
                  </div>

                  <label v-if="field.type === 'enum'" class="pg-vfield">
                    <span>Allowed values (comma-separated)</span>
                    <input
                      v-model="field.enumValues"
                      type="text"
                      class="pg-input"
                      placeholder="member, editor, admin"
                      @input="syncVisualToCode"
                    />
                  </label>

                  <div class="pg-vchecks">
                    <label class="pg-check">
                      <input v-model="field.optional" type="checkbox" @change="syncVisualToCode" />
                      <span>optional</span>
                    </label>
                    <label class="pg-check">
                      <input v-model="field.nullable" type="checkbox" @change="syncVisualToCode" />
                      <span>nullable</span>
                    </label>
                    <label
                      v-if="['string', 'email', 'url', 'enum'].includes(field.type)"
                      class="pg-check"
                    >
                      <input v-model="field.trim" type="checkbox" @change="syncVisualToCode" />
                      <span>trim()</span>
                    </label>
                    <label
                      v-if="['string', 'integer', 'number', 'boolean', 'duration'].includes(field.type)"
                      class="pg-check"
                    >
                      <input v-model="field.coerce" type="checkbox" @change="syncVisualToCode" />
                      <span>coerce()</span>
                    </label>
                    <label v-if="field.type === 'url' || field.type === 'uri'" class="pg-check">
                      <input v-model="field.httpsOnly" type="checkbox" @change="syncVisualToCode" />
                      <span>https only</span>
                    </label>
                    <label v-if="field.type === 'isoDateTime'" class="pg-check">
                      <input v-model="field.isoOffset" type="checkbox" @change="syncVisualToCode" />
                      <span>allow offset</span>
                    </label>
                  </div>
                </div>
              </div>
            </div>

            <button type="button" class="pg-add-row" @click="addVisualField">
              + Add field
            </button>

            <div class="pg-visual-policies">
              <label class="pg-vfield">
                <span>Unknown keys</span>
                <select v-model="visualUnknownKeys" class="pg-select" @change="syncVisualToCode">
                  <option value="strip">strip (default)</option>
                  <option value="preserve">preserve</option>
                  <option value="reject">reject</option>
                </select>
              </label>
              <label class="pg-vfield">
                <span>Wire naming</span>
                <select v-model="visualNaming" class="pg-select" @change="syncVisualToCode">
                  <option value="none">exact</option>
                  <option value="snakeCase">snake_case</option>
                  <option value="kebabCase">kebab-case</option>
                  <option value="pascalCase">PascalCase</option>
                </select>
              </label>
              <label class="pg-vfield">
                <span>Sibling rule (first 2)</span>
                <select v-model="visualSibling" class="pg-select" @change="syncVisualToCode">
                  <option value="none">none</option>
                  <option value="atLeastOneOf">atLeastOneOf</option>
                  <option value="exactlyOneOf">exactlyOneOf</option>
                  <option value="mutuallyExclusive">mutuallyExclusive</option>
                  <option value="requiredTogether">requiredTogether</option>
                </select>
              </label>
            </div>
          </div>
        </div>
      </section>

      <!-- RIGHT PANE: Input (top) + Result (bottom) -->
      <div class="pg-pane-right">
        <!-- INPUT PANEL -->
        <section class="pg-subpane pg-subpane-input">
          <div class="pg-pane-head">
            <div class="pg-seg" role="tablist" aria-label="Input mode">
              <button
                type="button"
                class="pg-seg-btn"
                :class="{ 'is-active': inputMode === 'form' }"
                @click="inputMode = 'form'"
              >
                Form
              </button>
              <button
                type="button"
                class="pg-seg-btn"
                :class="{ 'is-active': inputMode === 'json' }"
                @click="inputMode = 'json'"
              >
                JSON
              </button>
            </div>

            <div class="pg-pane-actions">
              <button type="button" class="pg-ghost-btn" @click="fillMock">
                Fill mock
              </button>
              <button type="button" class="pg-ghost-btn" @click="breakInput">
                Break
              </button>
              <button
                type="button"
                class="pg-ghost-btn"
                :class="{ 'is-lit': hasExtraKey }"
                @click="injectExtraKey"
              >
                {{ hasExtraKey ? '− Extra key' : '+ Extra key' }}
              </button>
            </div>
          </div>

          <div v-if="mockNotice" class="pg-inline-note">{{ mockNotice }}</div>

          <!-- Auto-generated Form view -->
          <div v-show="inputMode === 'form'" class="pg-pane-body pg-form-body">
            <div v-if="formFields.length > 0 && parsedInputObject" class="pg-form-list">
              <div
                v-for="field in formFields"
                :key="field.name"
                class="pg-frow"
                :class="{
                  'has-err': (issuesByField[field.name] ?? []).some((i) => i.severity === 'error'),
                  'has-warn':
                    !(issuesByField[field.name] ?? []).some((i) => i.severity === 'error') &&
                    (issuesByField[field.name] ?? []).some((i) => i.severity === 'warning'),
                }"
              >
                <div class="pg-frow-main">
                  <div class="pg-frow-label">
                    <code>{{ field.name }}</code>
                    <span v-if="field.optional" class="pg-tag">opt</span>
                    <span v-if="field.nullable" class="pg-tag">null</span>
                  </div>

                  <div class="pg-frow-ctrl">
                    <select
                      v-if="field.kind === 'enum' && field.choices"
                      class="pg-select"
                      :value="readFormValue(field) ?? ''"
                      @change="updateFormField(field, ($event.target as HTMLSelectElement).value)"
                    >
                      <option
                        v-if="!field.choices.includes(String(readFormValue(field) ?? ''))"
                        :value="String(readFormValue(field) ?? '')"
                      >
                        {{ String(readFormValue(field) ?? '(unset)') }}
                      </option>
                      <option v-for="c in field.choices" :key="c" :value="c">
                        {{ c }}
                      </option>
                    </select>

                    <label v-else-if="field.kind === 'boolean'" class="pg-bool-toggle">
                      <input
                        type="checkbox"
                        :checked="Boolean(readFormValue(field))"
                        @change="updateFormField(field, ($event.target as HTMLInputElement).checked)"
                      />
                      <span>{{ Boolean(readFormValue(field)) ? 'true' : 'false' }}</span>
                    </label>

                    <input
                      v-else-if="field.kind === 'integer' || field.kind === 'number'"
                      type="text"
                      inputmode="decimal"
                      class="pg-input pg-mono"
                      :value="readFormValue(field) === undefined || readFormValue(field) === null ? '' : String(readFormValue(field))"
                      :placeholder="field.hint || (field.nullable ? 'null' : '0')"
                      @input="onNumberInput(field, ($event.target as HTMLInputElement).value)"
                    />

                    <input
                      v-else-if="field.kind === 'json'"
                      type="text"
                      class="pg-input pg-mono"
                      :value="formatJsonFieldValue(readFormValue(field))"
                      placeholder="{ ... } or [ ... ]"
                      @change="onJsonFieldInput(field, ($event.target as HTMLInputElement).value)"
                    />

                    <input
                      v-else
                      type="text"
                      class="pg-input pg-mono"
                      :value="readFormValue(field) === undefined || readFormValue(field) === null ? '' : String(readFormValue(field))"
                      :placeholder="field.hint || (field.optional ? 'optional' : '')"
                      @input="updateFormField(field, ($event.target as HTMLInputElement).value)"
                    />

                    <button
                      v-if="field.optional && readFormValue(field) !== undefined"
                      type="button"
                      class="pg-mini-btn"
                      title="Omit optional key"
                      @click="updateFormField(field, undefined)"
                    >
                      omit
                    </button>
                    <button
                      v-if="field.nullable && readFormValue(field) !== null"
                      type="button"
                      class="pg-mini-btn"
                      title="Set to null"
                      @click="updateFormField(field, null)"
                    >
                      null
                    </button>
                  </div>
                </div>

                <div v-if="field.hint && !(issuesByField[field.name]?.length)" class="pg-frow-hint">
                  Expected: {{ field.hint }}
                </div>

                <div
                  v-for="(issue, idx) in issuesByField[field.name] ?? []"
                  :key="idx"
                  class="pg-frow-issue"
                  :class="`is-${issue.severity}`"
                >
                  <span>{{ issue.message }}</span>
                  <code>{{ issue.code }}</code>
                </div>
              </div>
            </div>

            <div v-else class="pg-empty-form">
              <p v-if="!parsedInputObject">
                Current input is not a JSON object. Edit it in the JSON tab.
              </p>
              <p v-else>
                This top-level schema is not an object. Edit its payload in JSON.
              </p>
              <button type="button" class="pg-ghost-btn" @click="inputMode = 'json'">
                Switch to JSON
              </button>
            </div>
          </div>

          <!-- JSON Input Editor -->
          <div v-show="inputMode === 'json'" class="pg-pane-body pg-editor-wrap">
            <CodeEditor
              v-model="inputJson"
              lang="json"
              aria-label="JSON payload editor"
            />
            <div v-if="evalResult?.parseError" class="pg-diag-bar is-error">
              <span class="pg-diag-msg">{{ evalResult.parseError }}</span>
            </div>
          </div>
        </section>

        <!-- OUTPUT PANEL -->
        <section class="pg-subpane pg-subpane-output">
          <div class="pg-pane-head">
            <div class="pg-out-left">
              <span class="pg-status" :class="`is-${statusSummary.tone}`">
                {{ statusSummary.text }}
              </span>

              <div class="pg-tabs" role="tablist" aria-label="Output view">
                <button
                  type="button"
                  class="pg-tab"
                  :class="{ 'is-active': outputTab === 'result' }"
                  @click="outputTab = 'result'"
                >
                  Output
                </button>
                <button
                  type="button"
                  class="pg-tab"
                  :class="{ 'is-active': outputTab === 'transport' }"
                  @click="outputTab = 'transport'"
                >
                  toTransport()
                </button>
                <button
                  type="button"
                  class="pg-tab"
                  :class="{ 'is-active': outputTab === 'schema' }"
                  @click="outputTab = 'schema'"
                >
                  JSON Schema
                </button>
              </div>
            </div>

            <button
              type="button"
              class="pg-ghost-btn"
              :disabled="!activeOutputCopyText"
              @click="copyText(activeOutputCopyText, copiedOutput)"
            >
              {{ copiedOutput ? 'Copied' : 'Copy' }}
            </button>
          </div>

          <!-- Result tab -->
          <div v-show="outputTab === 'result'" class="pg-pane-body pg-out-body">
            <div v-if="evalResult?.schemaError" class="pg-out-error">
              <strong>Schema parse error (line {{ evalResult.line ?? 1 }}, col {{ evalResult.column ?? 1 }})</strong>
              <p>{{ evalResult.schemaError }}</p>
            </div>

            <div v-else-if="evalResult?.parseError" class="pg-out-error">
              <strong>JSON syntax error</strong>
              <p>{{ evalResult.parseError }}</p>
            </div>

            <template v-else-if="evalResult?.ok">
              <!-- Issues list (errors & warnings) -->
              <div v-if="(evalResult.issues?.length ?? 0) > 0" class="pg-issues">
                <div
                  v-for="(issue, idx) in evalResult.issues"
                  :key="idx"
                  class="pg-issue"
                  :class="`is-${issue.severity}`"
                >
                  <div class="pg-issue-top">
                    <span class="pg-issue-sev">{{ issue.severity }}</span>
                    <code class="pg-issue-ptr">{{ issue.pointer }}</code>
                    <code class="pg-issue-code">{{ issue.code }}</code>
                  </div>
                  <div class="pg-issue-msg">{{ issue.message }}</div>
                </div>
              </div>

              <!-- Parsed value when valid -->
              <div v-if="evalResult.isValid" class="pg-parsed-block">
                <div class="pg-parsed-label">Parsed Dart output</div>
                <pre class="pg-json-pre"><code>{{ formattedParsedValue }}</code></pre>
              </div>
            </template>
          </div>

          <!-- toTransport() tab -->
          <div v-show="outputTab === 'transport'" class="pg-pane-body pg-out-body">
            <pre v-if="formattedTransport" class="pg-json-pre"><code>{{ formattedTransport }}</code></pre>
            <div v-else class="pg-out-muted">Fix schema or JSON syntax to inspect the transport payload.</div>
          </div>

          <!-- JSON Schema tab -->
          <div v-show="outputTab === 'schema'" class="pg-pane-body pg-out-body">
            <div v-if="evalResult?.exportNotice" class="pg-export-notice">
              {{ evalResult.exportNotice }}
            </div>
            <pre v-else-if="evalResult?.jsonSchema" class="pg-json-pre"><code>{{ evalResult.jsonSchema }}</code></pre>
            <div v-else class="pg-out-muted">No JSON Schema available for the current state.</div>
          </div>
        </section>
      </div>
    </main>
  </div>
</template>

<style scoped>
.pg-shell {
  --pg-bg: #f7f5f0;
  --pg-surface: #fcfbf8;
  --pg-panel: #faf9f6;
  --pg-border: rgba(24, 21, 18, 0.1);
  --pg-border-soft: rgba(24, 21, 18, 0.06);
  --pg-text: #1c1916;
  --pg-muted: #6c645b;
  --pg-accent: #c2410c;
  --pg-accent-soft: rgba(194, 65, 12, 0.1);

  display: flex;
  flex-direction: column;
  height: calc(100vh - var(--vp-nav-height, 64px));
  min-height: 620px;
  background: var(--pg-bg);
  color: var(--pg-text);
  font-family: var(--vp-font-family-base);
}

.dark .pg-shell {
  --pg-bg: #0f0e0d;
  --pg-surface: #151412;
  --pg-panel: #131210;
  --pg-border: rgba(243, 240, 234, 0.1);
  --pg-border-soft: rgba(243, 240, 234, 0.06);
  --pg-text: #efeae2;
  --pg-muted: #9b9287;
  --pg-accent: #fb923c;
  --pg-accent-soft: rgba(251, 146, 60, 0.14);
}

/* Top toolbar */
.pg-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 10px 18px;
  background: var(--pg-surface);
  border-bottom: 1px solid var(--pg-border);
  flex-wrap: wrap;
}

.pg-toolbar-left,
.pg-toolbar-right {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}

.pg-brand {
  font-size: 13px;
  font-weight: 700;
  letter-spacing: -0.01em;
  color: var(--pg-text);
  padding-right: 10px;
  border-right: 1px solid var(--pg-border);
}

.pg-presets {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-wrap: wrap;
}

.pg-preset {
  border: 1px solid transparent;
  background: transparent;
  color: var(--pg-muted);
  font-size: 12.5px;
  font-weight: 500;
  padding: 4px 10px;
  border-radius: 6px;
  cursor: pointer;
  transition: background 0.12s ease, color 0.12s ease, border-color 0.12s ease;
}

.pg-preset:hover {
  color: var(--pg-text);
  background: var(--pg-border-soft);
}

.pg-preset.is-active {
  color: var(--pg-accent);
  background: var(--pg-accent-soft);
  border-color: rgba(194, 65, 12, 0.2);
  font-weight: 600;
}

.dark .pg-preset.is-active {
  border-color: rgba(251, 146, 60, 0.25);
}

.pg-runtime {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  color: var(--pg-muted);
  padding: 4px 8px;
}

.pg-dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: #a8a29e;
}

.pg-runtime.is-ready .pg-dot {
  background: #16a34a;
}

.pg-runtime.is-error .pg-dot {
  background: #dc2626;
}

.pg-timing {
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
  color: var(--pg-text);
  opacity: 0.72;
  padding-left: 4px;
  border-left: 1px solid var(--pg-border);
}

/* Segmented control */
.pg-seg {
  display: inline-flex;
  padding: 2px;
  background: var(--pg-border-soft);
  border-radius: 7px;
  gap: 2px;
}

.pg-seg-btn {
  border: 0;
  background: transparent;
  color: var(--pg-muted);
  font-size: 12px;
  font-weight: 500;
  padding: 4px 10px;
  border-radius: 5px;
  cursor: pointer;
  transition: background 0.12s ease, color 0.12s ease;
}

.pg-seg-btn:hover {
  color: var(--pg-text);
}

.pg-seg-btn.is-active {
  background: var(--pg-surface);
  color: var(--pg-text);
  font-weight: 600;
  box-shadow: 0 1px 2px rgba(0, 0, 0, 0.06);
}

.pg-btn {
  border: 1px solid var(--pg-border);
  background: var(--pg-text);
  color: var(--pg-surface);
  font-size: 12px;
  font-weight: 600;
  padding: 5px 12px;
  border-radius: 6px;
  cursor: pointer;
  transition: opacity 0.12s ease;
}

.pg-btn:hover {
  opacity: 0.88;
}

.pg-ghost-btn {
  border: 1px solid var(--pg-border);
  background: transparent;
  color: var(--pg-muted);
  font-size: 12px;
  font-weight: 500;
  padding: 4px 9px;
  border-radius: 6px;
  cursor: pointer;
  transition: color 0.12s ease, border-color 0.12s ease, background 0.12s ease;
}

.pg-ghost-btn:hover:not(:disabled) {
  color: var(--pg-text);
  border-color: rgba(24, 21, 18, 0.22);
  background: var(--pg-border-soft);
}

.dark .pg-ghost-btn:hover:not(:disabled) {
  border-color: rgba(243, 240, 234, 0.24);
}

.pg-ghost-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.pg-ghost-btn.is-lit {
  color: var(--pg-accent);
  border-color: rgba(194, 65, 12, 0.35);
  background: var(--pg-accent-soft);
}

.pg-fatal {
  padding: 10px 18px;
  background: rgba(220, 38, 38, 0.08);
  border-bottom: 1px solid rgba(220, 38, 38, 0.22);
  color: #b91c1c;
  font-size: 13px;
}

/* Workbench grid */
.pg-workbench {
  flex: 1 1 auto;
  min-height: 0;
  display: grid;
  grid-template-columns: minmax(0, 1.08fr) minmax(0, 0.92fr);
}

.pg-pane-schema {
  display: flex;
  flex-direction: column;
  min-height: 0;
  border-right: 1px solid var(--pg-border);
  background: var(--pg-panel);
}

.pg-pane-right {
  display: grid;
  grid-template-rows: minmax(0, 0.92fr) minmax(0, 1.08fr);
  min-height: 0;
  background: var(--pg-panel);
}

.pg-subpane {
  display: flex;
  flex-direction: column;
  min-height: 0;
}

.pg-subpane-input {
  border-bottom: 1px solid var(--pg-border);
}

.pg-pane-head {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 8px 14px;
  background: var(--pg-surface);
  border-bottom: 1px solid var(--pg-border-soft);
  flex-wrap: wrap;
}

.pg-pane-actions {
  display: flex;
  align-items: center;
  gap: 6px;
}

.pg-pane-body {
  flex: 1 1 auto;
  min-height: 0;
  display: flex;
  flex-direction: column;
  overflow: auto;
}

.pg-editor-wrap {
  overflow: hidden;
}

/* Diagnostic bar under code editor */
.pg-diag-bar {
  flex: 0 0 auto;
  display: flex;
  align-items: baseline;
  gap: 10px;
  padding: 8px 14px;
  font-size: 12.5px;
  border-top: 1px solid rgba(220, 38, 38, 0.22);
  background: rgba(220, 38, 38, 0.06);
  color: #b91c1c;
}

.dark .pg-diag-bar {
  color: #fca5a5;
  background: rgba(220, 38, 38, 0.14);
}

.pg-diag-loc {
  font-family: var(--vp-font-family-mono);
  font-weight: 700;
  white-space: nowrap;
}

.pg-editor-hint {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding: 6px 14px;
  font-size: 11.5px;
  color: var(--pg-muted);
  background: var(--pg-surface);
  border-top: 1px solid var(--pg-border-soft);
}

.pg-editor-hint code,
.pg-editor-hint kbd {
  font-family: var(--vp-font-family-mono);
  font-size: 11px;
  padding: 1px 4px;
  border-radius: 4px;
  border: 1px solid var(--pg-border);
  background: var(--pg-panel);
  color: var(--pg-text);
}

.pg-link-btn {
  border: 0;
  background: transparent;
  color: var(--pg-accent);
  font-size: 11.5px;
  font-weight: 600;
  cursor: pointer;
  padding: 0;
}

.pg-link-btn:hover {
  text-decoration: underline;
}

/* Clickable API reference drawer */
.pg-api-drawer {
  flex: 0 0 auto;
  max-height: 210px;
  overflow-y: auto;
  padding: 10px 14px;
  background: var(--pg-surface);
  border-bottom: 1px solid var(--pg-border);
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.pg-api-group {
  display: flex;
  flex-direction: column;
  gap: 5px;
}

.pg-api-title {
  font-size: 10.5px;
  font-weight: 700;
  text-transform: uppercase;
  letter-spacing: 0.05em;
  color: var(--pg-muted);
}

.pg-api-chips {
  display: flex;
  flex-wrap: wrap;
  gap: 5px;
}

.pg-api-chip {
  border: 1px solid var(--pg-border);
  background: var(--pg-panel);
  color: var(--pg-text);
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
  padding: 3px 8px;
  border-radius: 5px;
  cursor: pointer;
  transition: border-color 0.12s ease, color 0.12s ease, background 0.12s ease;
}

.pg-api-chip:hover {
  border-color: var(--pg-accent);
  color: var(--pg-accent);
  background: var(--pg-accent-soft);
}

.pg-frow-hint {
  font-size: 11px;
  color: var(--pg-muted);
  padding-left: 2px;
}

.pg-inline-note {
  padding: 6px 14px;
  font-size: 12px;
  color: #92400e;
  background: rgba(217, 119, 6, 0.08);
  border-bottom: 1px solid rgba(217, 119, 6, 0.18);
}

.dark .pg-inline-note {
  color: #fcd34d;
}

/* Visual progressive-disclosure builder */
.pg-visual-body {
  padding: 14px;
}

.pg-visual-notice {
  padding: 18px;
  border: 1px solid var(--pg-border);
  border-radius: 10px;
  background: var(--pg-surface);
  font-size: 13.5px;
  line-height: 1.55;
  color: var(--pg-muted);
}

.pg-visual-notice p {
  margin: 0 0 12px;
}

.pg-visual-notice-actions {
  display: flex;
  gap: 8px;
}

.pg-visual-inner {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.pg-visual-list {
  display: flex;
  flex-direction: column;
  border: 1px solid var(--pg-border);
  border-radius: 8px;
  background: var(--pg-surface);
  overflow: hidden;
}

.pg-vrow + .pg-vrow {
  border-top: 1px solid var(--pg-border-soft);
}

.pg-vrow-head {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 9px 12px;
  cursor: pointer;
  user-select: none;
  font-size: 13px;
}

.pg-vrow-head:hover {
  background: var(--pg-border-soft);
}

.pg-vrow-caret {
  color: var(--pg-muted);
  font-size: 11px;
  width: 12px;
}

.pg-vrow-name {
  font-family: var(--vp-font-family-mono);
  font-weight: 600;
  color: var(--pg-text);
}

.pg-vrow-type {
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
  color: var(--pg-accent);
  background: var(--pg-accent-soft);
  padding: 1px 7px;
  border-radius: 999px;
}

.pg-vrow-meta {
  flex: 1 1 auto;
  font-size: 12px;
  color: var(--pg-muted);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.pg-vrow-del {
  border: 0;
  background: transparent;
  color: var(--pg-muted);
  font-size: 16px;
  line-height: 1;
  padding: 2px 6px;
  border-radius: 4px;
  cursor: pointer;
}

.pg-vrow-del:hover {
  color: #dc2626;
  background: rgba(220, 38, 38, 0.08);
}

.pg-vrow-edit {
  padding: 10px 14px 14px;
  border-top: 1px solid var(--pg-border-soft);
  background: var(--pg-panel);
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.pg-vgrid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 10px;
}

.pg-vfield {
  display: flex;
  flex-direction: column;
  gap: 4px;
  font-size: 11.5px;
  color: var(--pg-muted);
}

.pg-vchecks {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  padding-top: 2px;
}

.pg-check {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  color: var(--pg-text);
  cursor: pointer;
}

.pg-add-row {
  align-self: flex-start;
  border: 1px dashed var(--pg-border);
  background: transparent;
  color: var(--pg-text);
  font-size: 12.5px;
  font-weight: 500;
  padding: 6px 12px;
  border-radius: 7px;
  cursor: pointer;
}

.pg-add-row:hover {
  border-color: var(--pg-accent);
  color: var(--pg-accent);
}

.pg-visual-policies {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 10px;
  padding-top: 10px;
  border-top: 1px solid var(--pg-border-soft);
}

/* Form controls */
.pg-input,
.pg-select {
  width: 100%;
  box-sizing: border-box;
  border: 1px solid var(--pg-border);
  background: var(--pg-surface);
  color: var(--pg-text);
  font-size: 12.5px;
  padding: 6px 9px;
  border-radius: 6px;
  outline: none;
  transition: border-color 0.12s ease;
}

.pg-input:focus,
.pg-select:focus {
  border-color: var(--pg-accent);
}

.pg-mono {
  font-family: var(--vp-font-family-mono);
}

/* Auto-generated Form view */
.pg-form-body {
  padding: 10px 14px;
}

.pg-form-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.pg-frow {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 6px 8px;
  border-radius: 7px;
  border: 1px solid transparent;
}

.pg-frow.has-err {
  background: rgba(220, 38, 38, 0.045);
  border-color: rgba(220, 38, 38, 0.18);
}

.pg-frow.has-warn {
  background: rgba(217, 119, 6, 0.05);
  border-color: rgba(217, 119, 6, 0.2);
}

.pg-frow-main {
  display: grid;
  grid-template-columns: minmax(105px, 0.38fr) minmax(0, 1fr);
  align-items: center;
  gap: 10px;
}

.pg-frow-label {
  display: flex;
  align-items: center;
  gap: 5px;
  font-size: 12.5px;
  min-width: 0;
}

.pg-frow-label code {
  font-family: var(--vp-font-family-mono);
  font-weight: 600;
  color: var(--pg-text);
  background: transparent;
  padding: 0;
  overflow: hidden;
  text-overflow: ellipsis;
}

.pg-tag {
  font-size: 10px;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.03em;
  color: var(--pg-muted);
  background: var(--pg-border-soft);
  padding: 1px 5px;
  border-radius: 4px;
}

.pg-frow-ctrl {
  display: flex;
  align-items: center;
  gap: 6px;
}

.pg-bool-toggle {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  font-family: var(--vp-font-family-mono);
  font-size: 12.5px;
  cursor: pointer;
}

.pg-mini-btn {
  flex: 0 0 auto;
  border: 1px solid var(--pg-border);
  background: transparent;
  color: var(--pg-muted);
  font-size: 11px;
  padding: 3px 6px;
  border-radius: 5px;
  cursor: pointer;
}

.pg-mini-btn:hover {
  color: var(--pg-text);
  background: var(--pg-border-soft);
}

.pg-frow-issue {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px;
  font-size: 11.5px;
  padding-left: 2px;
}

.pg-frow-issue.is-error {
  color: #b91c1c;
}

.pg-frow-issue.is-warning {
  color: #b45309;
}

.dark .pg-frow-issue.is-error {
  color: #fca5a5;
}

.dark .pg-frow-issue.is-warning {
  color: #fcd34d;
}

.pg-frow-issue code {
  font-family: var(--vp-font-family-mono);
  font-size: 10.5px;
  opacity: 0.75;
  background: transparent;
  padding: 0;
}

.pg-empty-form {
  margin: auto;
  text-align: center;
  padding: 20px;
  color: var(--pg-muted);
  font-size: 13px;
}

.pg-empty-form p {
  margin: 0 0 10px;
}

/* Output pane */
.pg-out-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-wrap: wrap;
}

.pg-status {
  display: inline-flex;
  align-items: center;
  font-size: 12px;
  font-weight: 600;
  padding: 3px 9px;
  border-radius: 999px;
}

.pg-status.is-ok {
  color: #15803d;
  background: rgba(22, 163, 74, 0.12);
}

.pg-status.is-warn {
  color: #b45309;
  background: rgba(217, 119, 6, 0.14);
}

.pg-status.is-error {
  color: #b91c1c;
  background: rgba(220, 38, 38, 0.12);
}

.pg-status.is-muted {
  color: var(--pg-muted);
  background: var(--pg-border-soft);
}

.dark .pg-status.is-ok {
  color: #86efac;
}

.dark .pg-status.is-warn {
  color: #fcd34d;
}

.dark .pg-status.is-error {
  color: #fca5a5;
}

.pg-tabs {
  display: flex;
  align-items: center;
  gap: 2px;
}

.pg-tab {
  border: 0;
  background: transparent;
  color: var(--pg-muted);
  font-size: 12px;
  font-weight: 500;
  padding: 4px 8px;
  border-radius: 5px;
  cursor: pointer;
}

.pg-tab:hover {
  color: var(--pg-text);
}

.pg-tab.is-active {
  color: var(--pg-text);
  font-weight: 600;
  background: var(--pg-border-soft);
}

.pg-out-body {
  padding: 14px;
  gap: 12px;
}

.pg-issues {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.pg-issue {
  padding: 9px 11px;
  border-radius: 7px;
  border: 1px solid var(--pg-border-soft);
  background: var(--pg-surface);
}

.pg-issue.is-error {
  border-left: 3px solid #dc2626;
}

.pg-issue.is-warning {
  border-left: 3px solid #d97706;
}

.pg-issue-top {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 3px;
  font-size: 11.5px;
}

.pg-issue-sev {
  font-weight: 700;
  text-transform: uppercase;
  font-size: 10px;
  letter-spacing: 0.04em;
}

.pg-issue.is-error .pg-issue-sev {
  color: #dc2626;
}

.pg-issue.is-warning .pg-issue-sev {
  color: #d97706;
}

.pg-issue-ptr {
  font-family: var(--vp-font-family-mono);
  font-weight: 600;
  color: var(--pg-text);
  background: transparent;
  padding: 0;
}

.pg-issue-code {
  margin-left: auto;
  font-family: var(--vp-font-family-mono);
  font-size: 11px;
  color: var(--pg-muted);
  background: var(--pg-border-soft);
  padding: 1px 6px;
  border-radius: 4px;
}

.pg-issue-msg {
  font-size: 13px;
  color: var(--pg-text);
}

.pg-parsed-block {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.pg-parsed-label {
  font-size: 11px;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.05em;
  color: var(--pg-muted);
}

.pg-json-pre {
  margin: 0;
  padding: 12px 14px;
  border-radius: 8px;
  border: 1px solid var(--pg-border-soft);
  background: var(--pg-surface);
  font-family: var(--vp-font-family-mono);
  font-size: 12.5px;
  line-height: 1.55;
  color: var(--pg-text);
  overflow: auto;
}

.pg-json-pre code {
  font: inherit;
  background: transparent;
  padding: 0;
}

.pg-out-error {
  padding: 12px 14px;
  border-radius: 8px;
  border: 1px solid rgba(220, 38, 38, 0.25);
  background: rgba(220, 38, 38, 0.06);
  color: #b91c1c;
  font-size: 13px;
}

.dark .pg-out-error {
  color: #fca5a5;
}

.pg-out-error p {
  margin: 4px 0 0;
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
}

.pg-export-notice,
.pg-out-muted {
  padding: 12px 14px;
  border-radius: 8px;
  border: 1px solid var(--pg-border-soft);
  background: var(--pg-surface);
  color: var(--pg-muted);
  font-size: 13px;
  line-height: 1.5;
}

@media (max-width: 960px) {
  .pg-shell {
    height: auto;
    min-height: 100vh;
  }

  .pg-workbench {
    grid-template-columns: 1fr;
  }

  .pg-pane-schema {
    min-height: 400px;
    border-right: 0;
    border-bottom: 1px solid var(--pg-border);
  }

  .pg-pane-right {
    grid-template-rows: auto auto;
  }

  .pg-subpane-input {
    min-height: 300px;
  }

  .pg-subpane-output {
    min-height: 280px;
  }

  .pg-visual-policies {
    grid-template-columns: 1fr;
  }
}
</style>
